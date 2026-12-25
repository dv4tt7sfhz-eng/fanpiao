#!/bin/bash
cd /home/claude/sg/solid
while pgrep -f runall.sh >/dev/null; do sleep 5; done
for f in ../app4/shanggang/Resources/Assets.xcassets/x-*.imageset; do python3 all.py $(basename $f .imageset) 2>&1 | grep -v '^W0\|^I0\|INFO\|^WARN'; done
echo 动作好了
python3 all.py opening night pulse countlit buds stairs longroad 2>&1 | grep -v '^W0\|^I0\|INFO\|^WARN'
python3 film.py legs:2 push:3 pull:4 rest:5 between:6 opening:1:d done:7:d record:8:d 2>&1 | grep -v "^W0\|^I0\|INFO\|^WARN"
python3 exact.py 2>&1 | tail -3
python3 srvid.py ../app4/shanggang/Resources/Video/clip03.mp4 /tmp/clip03.mp4 265,150,505,390
[ -f ../app4/shanggang/Resources/Solid/wall.s3d ] || python3 all.py wall
python3 wpack.py
echo 第二批好了
