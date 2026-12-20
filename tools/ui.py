import subprocess,re,html
def sh(*a): return subprocess.run(['adb','shell',*a],capture_output=True,text=True,timeout=30).stdout
def nodes():
    sh('uiautomator dump /sdcard/ui.xml'); x=sh('cat /sdcard/ui.xml'); sh('rm -f /sdcard/ui.xml'); r=[]
    for n in re.findall(r'<node [^>]*>',x):
        a=dict(re.findall(r'([\w-]+)="([^"]*)"',n)); l=html.unescape(a.get('text') or a.get('content-desc') or '')
        b=list(map(int,re.findall(r'\d+',a['bounds'])))
        if l or a.get('class','').endswith(('EditText','CheckBox','Spinner')): r.append((l,a['class'].split('.')[-1],a.get('resource-id','').split('/')[-1],(b[0]+b[2])//2,(b[1]+b[3])//2))
    return r
if __name__=='__main__':
    for l,c,i,x,y in nodes(): print(re.sub(r'([0-9A-F]{2}:){4}','**:',re.sub(r'[0-9a-fA-F]{32}','<key>',l))[:110],'|',c,i,x,y)
