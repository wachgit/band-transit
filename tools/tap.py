# 使い方: tap.py ラベル … 文字が一致する項目を順に押し、最後の画面を表示する
import os,sys,time,subprocess
from ui import nodes,sh
for want in sys.argv[1:]:
    if want=='BACK': sh('input keyevent 4'); time.sleep(1.5); continue
    if want=='SWIPE': sh('input swipe 1200 1300 300 1300 300'); time.sleep(1.5); continue
    if want=='DOWN': sh('input swipe 800 1900 800 700 400'); time.sleep(1.5); continue
    n=nodes(); m=[k for k in n if k[0]==want] or [k for k in n if want in k[0] or want==k[2]]
    if not m: print('見つからない:',want); break
    sh(f'input tap {m[0][3]} {m[0][4]}'); time.sleep(2)
subprocess.run([sys.executable,os.path.join(os.path.dirname(os.path.abspath(__file__)),'ui.py')])
