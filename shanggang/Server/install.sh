#!/bin/bash
# 装到服务器上：bash install.sh <公网 IP> [给 AI 用的网址]。重复运行就是更新
# 有些 AI 运行代码的地方不能连纯数字的地址，所以给 AI 的地址可以另外写一个（见 relay.py）
set -e
IP=$1; PUB=${2:-https://$1}; H=$(cd "$(dirname "$0")"; pwd); PY=$(command -v python3.11)
test -n "$IP" && test -n "$PY" && test -f /etc/letsencrypt/live/$IP/fullchain.pem
id sg >/dev/null 2>&1 || useradd -r -s /sbin/nologin sg
mkdir -p /opt/sg/app; test -f $H/fanpiao.py; install -m 644 $H/fanpiao.py $H/shanggang.py /opt/sg/app/; chmod 755 /opt/sg /opt/sg/app
cat > /etc/systemd/system/sg.service <<X
[Unit]
Description=shanggang
After=network-online.target
Wants=network-online.target
[Service]
User=sg
Group=sg
Environment=SG_PUBLIC=$PUB SG_PORT=443 SG_BIND=0.0.0.0 SG_DB=/var/lib/sg/sg.db SG_CERT=/run/sg PYTHONDONTWRITEBYTECODE=1
RuntimeDirectory=sg
RuntimeDirectoryMode=0700
StateDirectory=sg
StateDirectoryMode=0700
ExecStartPre=+/usr/bin/install -o sg -g sg -m 400 /etc/letsencrypt/live/$IP/fullchain.pem /etc/letsencrypt/live/$IP/privkey.pem /run/sg/
ExecStart=$PY -I /opt/sg/app/shanggang.py
Restart=always
RestartSec=3
AmbientCapabilities=CAP_NET_BIND_SERVICE
CapabilityBoundingSet=CAP_NET_BIND_SERVICE
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
MemoryMax=700M
LimitNOFILE=8192
[Install]
WantedBy=multi-user.target
X
cat > /etc/systemd/system/sg-cert.service <<X
[Unit]
Description=shanggang certificate renewal
After=network-online.target
[Service]
Type=oneshot
ExecStart=/opt/sg/cb/bin/certbot renew -q --no-random-sleep-on-renew --deploy-hook "systemctl restart sg"
X
cat > /etc/systemd/system/sg-cert.timer <<X
[Timer]
OnCalendar=*-*-* 03,09,15,21:20:00
RandomizedDelaySec=1200
Persistent=true
[Install]
WantedBy=timers.target
X
cat > /opt/sg/app/backup.py <<'X'
import sqlite3, time, os, glob
d = "/var/lib/sg/backup"; os.makedirs(d, 0o700, exist_ok=True); f = d + time.strftime("/%Y%m%d.db")
a = sqlite3.connect("/var/lib/sg/sg.db"); b = sqlite3.connect(f); a.backup(b); b.close(); a.close(); os.chmod(f, 0o600)
for x in sorted(glob.glob(d + "/*.db"))[:-3]: os.remove(x)
X
cat > /etc/systemd/system/sg-backup.service <<X
[Service]
Type=oneshot
User=sg
ExecStart=$PY -I /opt/sg/app/backup.py
X
cat > /etc/systemd/system/sg-backup.timer <<X
[Timer]
OnCalendar=*-*-* 04:40:00
Persistent=true
[Install]
WantedBy=timers.target
X
systemctl stop sgtls 2>/dev/null || true; systemctl reset-failed sgtls 2>/dev/null || true; rm -f /opt/sg/a.py
systemctl daemon-reload; systemctl enable -q sg sg-cert.timer sg-backup.timer; systemctl restart sg; systemctl start sg-cert.timer sg-backup.timer; sleep 2
systemctl start sg-backup && echo backup ok; systemctl start sg-cert && echo renew ok
echo "sg: $(systemctl is-active sg) $(systemctl is-enabled sg)"; curl -s -m 8 https://$IP/; echo
