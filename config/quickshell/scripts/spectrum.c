// Sound spectrum for the Ararya Shell visualizer.
//   spectrum BANDS FPS [TARGET]
// Listens to the current output through pw-record and prints one line per frame:
// BANDS levels from 0 to 1000, then BANDS peaks that hang a moment and fall. The stream is passive, so it never keeps the sound
// card awake; with no sound this program just sleeps.
#include <math.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/prctl.h>
#include <unistd.h>

#define RATE 48000
#define N 4096
static float ring[N], re[N], im[N], win[N];

static void fft(void) {
    for (int i = 1, j = 0; i < N; i++) {
        int bit = N >> 1;
        for (; j & bit; bit >>= 1) j ^= bit;
        j ^= bit;
        if (i < j) { float t = re[i]; re[i] = re[j]; re[j] = t; }
    }
    for (int len = 2; len <= N; len <<= 1) {
        float a = -2 * (float)M_PI / len, wr = cosf(a), wi = sinf(a);
        for (int i = 0; i < N; i += len) {
            float cr = 1, ci = 0;
            for (int k = i; k < i + len / 2; k++) {
                int m = k + len / 2;
                float xr = re[m] * cr - im[m] * ci, xi = re[m] * ci + im[m] * cr;
                re[m] = re[k] - xr; im[m] = im[k] - xi;
                re[k] += xr; im[k] += xi;
                float t = cr * wr - ci * wi; ci = cr * wi + ci * wr; cr = t;
            }
        }
    }
}

static int listen_to(const char *target) {
    int p[2];
    if (pipe(p)) exit(1);
    pid_t parent = getpid();
    if (fork() == 0) {
        prctl(PR_SET_PDEATHSIG, SIGTERM);   // never outlive the visualizer
        if (getppid() != parent) _exit(0);
        dup2(p[1], 1); close(p[0]); close(p[1]);
        char *args[20]; int n = 0;
        args[n++] = "pw-record"; args[n++] = "--raw";
        args[n++] = "--format"; args[n++] = "f32";
        args[n++] = "--rate"; args[n++] = "48000";
        args[n++] = "--channels"; args[n++] = "1";
        args[n++] = "--latency"; args[n++] = "15ms";
        if (target) { args[n++] = "--target"; args[n++] = (char *)target; }
        args[n++] = "-P";
        args[n++] = "{ stream.capture.sink = true node.passive = true node.name = ararya-visualizer media.name = \"Ararya visualizer\" }";
        args[n++] = "-"; args[n] = NULL;
        execvp(args[0], args);
        _exit(127);
    }
    close(p[1]);
    return p[0];
}

int main(int argc, char **argv) {
    int bands = argc > 1 ? atoi(argv[1]) : 48, fps = argc > 2 ? atoi(argv[2]) : 60;
    if (bands < 8) bands = 8;
    if (bands > 128) bands = 128;
    if (fps < 10) fps = 10;
    if (fps > 120) fps = 120;
    prctl(PR_SET_PDEATHSIG, SIGTERM);       // stop with the shell, even while asleep
    if (getppid() == 1) return 0;
    int fd = listen_to(argc > 3 ? argv[3] : NULL), hop = RATE / fps, fresh = 0, at = 0, have = 0;
    float level[128] = {0}, peak[128] = {0}, drop[128] = {0}, top = 0.02f, buf[1024];
    int quiet = 1;
    for (int i = 0; i < N; i++) win[i] = 0.5f - 0.5f * cosf(2 * (float)M_PI * i / (N - 1));

    for (;;) {
        struct pollfd pf = { fd, POLLIN, 0 };
        // while bars are still up, time out so they can fall; otherwise sleep until sound comes
        int r = poll(&pf, 1, quiet ? -1 : 1000 / fps + 40);
        if (r > 0) {
            ssize_t got = read(fd, (char *)buf + have, sizeof buf - have);
            if (got <= 0) return 1;
            int all = have + (int)got, n = all / 4;
            for (int i = 0; i < n; i++) { ring[at] = buf[i]; at = (at + 1) % N; }
            have = all - n * 4;
            memmove(buf, (char *)buf + n * 4, have);
            fresh += n;
            if (fresh < hop) continue;
            fresh %= hop;
        } else { memset(ring, 0, sizeof ring); fresh = 0; }

        float loud = 0;
        for (int i = 0; i < N; i++) {
            float v = ring[(at + i) % N];
            loud = fmaxf(loud, fabsf(v));
            re[i] = v * win[i]; im[i] = 0;
        }
        int sound = loud > 0.0004f;
        if (!sound && quiet) continue;
        float now[128] = {0}, best = 0;
        if (sound) {
            fft();
            for (int b = 0; b < bands; b++) {
                float lo = 45 * powf(13000 / 45.f, (float)b / bands), hi = 45 * powf(13000 / 45.f, (b + 1.f) / bands);
                float x = lo * N / RATE, y = hi * N / RATE, m = 0;
                if (y - x < 1) {            // narrow bass band: read between two bins
                    float c = (x + y) / 2; int i = (int)c; float f = c - i;
                    m = hypotf(re[i], im[i]) * (1 - f) + hypotf(re[i + 1], im[i + 1]) * f;
                } else for (int i = (int)x; i <= (int)y; i++) m = fmaxf(m, hypotf(re[i], im[i]));
                now[b] = m * 4 / N * powf((lo + hi) / 2 / 1000, 0.45f);   // music is quieter up high
                best = fmaxf(best, now[b]);
            }
            top = best > top ? top + (best - top) * 0.3f : fmaxf(0.004f, top * powf(0.5f, 1.f / (fps * 4)));
        }
        // each band lifts its neighbours a little, so the shape flows instead of spiking
        float slope = powf(0.62f, 48.f / bands);
        for (int b = 0; b < bands; b++) now[b] = fminf(1, powf(now[b] / top, 0.7f));
        for (int b = 1; b < bands; b++) now[b] = fmaxf(now[b], now[b - 1] * slope);
        for (int b = bands - 2; b >= 0; b--) now[b] = fmaxf(now[b], now[b + 1] * slope);
        int up = 0;
        float fall = expf(-1.f / (fps * 0.13f)), rise = 1 - expf(-1.f / (fps * 0.025f));
        for (int b = 0; b < bands; b++) {
            float v = now[b];
            level[b] = v > level[b] ? level[b] + (v - level[b]) * rise : fmaxf(v, level[b] * fall);
            // a peak waits 0.4 s, then falls faster and faster
            if (level[b] >= peak[b]) { peak[b] = level[b]; drop[b] = -0.4f; }
            else { drop[b] += 1.f / fps; if (drop[b] > 0) peak[b] = fmaxf(level[b], peak[b] - drop[b] * 2.2f / fps); }
            int out = (int)(level[b] * 1000 + 0.5f);
            if (out > 0) up = 1;
            printf(b ? " %d" : "%d", out);
        }
        for (int b = 0; b < bands; b++) { int out = (int)(peak[b] * 1000 + 0.5f); if (out > 0) up = 1; printf(" %d", out); }
        putchar('\n');
        if (fflush(stdout)) return 0;
        quiet = !sound && !up;
        if (quiet) { memset(level, 0, sizeof level); memset(peak, 0, sizeof peak); }
    }
}
