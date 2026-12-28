# Look of Dolphin and Qt apps, for the home folder given: qt-look.py HOME
import re,sys
from pathlib import Path
h=Path(sys.argv[1])
def put(path,vals):
    """Set keys in an ini file line by line, so everything else stays as it is"""
    lines=path.read_text(encoding='utf-8').splitlines() if path.exists() else []
    for section,pairs in vals.items():
        head=f'[{section}]'
        if head not in lines: lines+=([''] if lines and lines[-1] else [])+[head]
        for k,v in pairs.items():
            a=lines.index(head)+1
            b=next((i for i in range(a,len(lines)) if lines[i].startswith('[')),len(lines))
            at=next((i for i in range(a,b) if lines[i].split('=',1)[0].strip()==k),None)
            if at is not None: lines[at]=f'{k}={v}'
            else:
                while b>a and not lines[b-1].strip(): b-=1
                lines.insert(b,f'{k}={v}')
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text('\n'.join(lines)+'\n',encoding='utf-8')
# built by qtstyle/build.sh, or built into the programs from Nix
built=any(p.exists() for p in (h/'.local/share/ararya/desktop/share/ararya/style',Path('/etc/ararya/style')))
styled={v:built or (h/'.local/lib/qt6/plugins/styles'/f).exists() for v,f in (('5','ararya5.so'),('6','ararya.so'))}
# written by config/quickshell/scripts/icons.py
icons='Ararya' if (h/'.local/share/icons/Ararya/index.theme').exists() else 'Tela-circle-dark'
put(h/'.config/dolphinrc',{
 'General':{'RememberOpenedTabs':'false','BrowseThroughArchives':'true','ShowStatusBar':'Small','ShowFullPathInTitlebar':'false','OpenExternallyCalledFolderInNewTab':'true','CloseSplitViewChoice':'RightView'},
 'IconsMode':{'IconSize':'80','PreviewSize':'112','MaximumTextLines':'2','TextWidthIndex':'1'},
 'CompactMode':{'IconSize':'32','PreviewSize':'48'},
 'DetailsMode':{'IconSize':'32','PreviewSize':'32','LeftPadding':'12','RightPadding':'12'},
 'PlacesPanel':{'IconSize':'22'},'KFileDialog Settings':{'Places Icons Auto-resize':'false','Places Icons Static Size':'22'},
 'PreviewSettings':{'Plugins':'appimagethumbnail,audiothumbnail,comicbookthumbnail,cursorthumbnail,djvuthumbnail,ebookthumbnail,exrthumbnail,ffmpegthumbs,fontthumbnail,imagethumbnail,jpegthumbnail,kraorathumbnail,opendocumentthumbnail,svgthumbnail,textthumbnail,windowsexethumbnail,windowsimagethumbnail'},
 'MainWindow':{'MenuBar':'Disabled','ToolBarsMovable':'Disabled'},
 'MainWindow][Toolbar mainToolBar':{'ToolButtonStyle':'IconOnly','IconSize':'20'}})
put(h/'.config/kservicemenurc',{'Show':{'tagsfileitemaction':'false','kactivitymanagerd_fileitem_linking_plugin':'false'}})
put(h/'.config/kdeglobals',{'KDE':{'widgetStyle':'Ararya' if styled['6'] else 'Breeze'},'Icons':{'Theme':icons},'General':{'TerminalApplication':'kitty','TerminalService':'kitty.desktop'}})
for v in ('5','6'):
    q=h/f'.config/qt{v}ct/qt{v}ct.conf'
    if True:
        style='Ararya' if styled[v] else 'Fusion' if v=='5' else 'Breeze'
        put(q,{'Appearance':{'color_scheme_path':str(h/f'.config/qt{v}ct/colors/matugen.conf'),'custom_palette':'true','icon_theme':icons,'standard_dialogs':'default','style':style}})
        f='Space Grotesk,11,-1,5,500,0,0,0,0,0,0,0,0,0,0,1'; m='Iosevka Nerd Font,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1'
        if v=='5': f='Space Grotesk,11,-1,5,57,0,0,0,0,0'; m='Iosevka Nerd Font,11,-1,5,50,0,0,0,0,0'
        put(q,{'Fonts':{'general':f'"{f}"','fixed':f'"{m}"'},'Interface':{'stylesheets':str(h/f'.config/qt6ct/qss/ararya.qss'),'menus_have_icons':'true','toolbutton_style':'4'}})
# VLC: its controls in connected groups (the style paints them, see qtstyle/vlc.h). Your own arrangement stays
v=h/'.config/vlc/vlc-qt-interface.conf'
if 'MainToolbar2' not in (v.read_text(errors='replace') if v.exists() else ''):
    put(v,{'MainWindow':{'MainToolbar2':'"35-4;42;65;19;3;0-2;4;20;65;1;11;10;9;7"','FSCtoolbar':'"35-4;65;19;3;0-2;4;20;65;8"','status-bar-visible':'false'}})
# the sidebar keeps only the places people use
b=h/'.local/share/user-places.xbel'
if b.exists():
    s=b.read_text()
    def hide(m):
        t=m[0]
        if not re.search(r'href="(remote:|timeline:|recentlyused:|search:)',t): return t
        if '<IsHidden>' in t: return re.sub(r'<IsHidden>\w+</IsHidden>','<IsHidden>true</IsHidden>',t)
        return re.sub(r'(<metadata owner="http://www.kde.org">)',r'\1\n    <IsHidden>true</IsHidden>',t,count=1)
    b.write_text(re.sub(r'<bookmark .*?</bookmark>',hide,s,flags=re.S))
