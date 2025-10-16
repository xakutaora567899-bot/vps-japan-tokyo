#!/bin/bash
set -e
echo "🚀 Đang cài AWS KeepAlive Unified v2 (Tokyo)..."
apt update -y && apt install -y curl unzip logrotate

cat >/opt/aws_keepalive_unified.sh <<"AWS"
#!/bin/bash
set -e
LOG="/var/log/aws_keepalive_unified.log"
URL="https://ap-northeast-1.console.aws.amazon.com/ec2/home?region=ap-northeast-1#Instances:"
IPFILE="/var/lib/aws_keepalive_unified.last"
mkdir -p "$(dirname "$LOG")" "$(dirname "$IPFILE")"
touch "$LOG" "$IPFILE"
chmod 600 "$LOG" "$IPFILE"
echo "$(date -u '+%Y-%m-%d %H:%M:%S') [BOOT] VPS khởi động hoặc service restart" >> "$LOG"
while true; do
  NOW=$(date -u "+%Y-%m-%d %H:%M:%S")
  NEW_IP=$(curl -sS --max-time 10 https://ifconfig.me || curl -sS --max-time 10 https://ipinfo.io/ip || echo "")
  OLD_IP=$(cat "$IPFILE" 2>/dev/null || echo "")
  if [ -z "$NEW_IP" ]; then
    echo "$NOW [ERROR] Không lấy được IP public" >> "$LOG"
  elif [ "$NEW_IP" != "$OLD_IP" ]; then
    echo "$NEW_IP" > "$IPFILE"
    echo "$NOW [INFO] IP đổi: $OLD_IP → $NEW_IP" >> "$LOG"
  fi
  HTTP_CODE=$(curl -L -s -o /dev/null -w "%{http_code}" -A "Mozilla/5.0" "$URL" || echo "000")
  echo "$NOW [PING] AWS trả về: $HTTP_CODE" >> "$LOG"
  if [[ "$HTTP_CODE" != "200" && "$HTTP_CODE" != "301" && "$HTTP_CODE" != "302" ]]; then
    echo "$NOW [WARN] AWS không phản hồi, thử lại sau 1 phút" >> "$LOG"
    sleep 60
  else
    sleep 600
  fi
done
AWS
chmod +x /opt/aws_keepalive_unified.sh

cat >/etc/systemd/system/aws-keepalive-unified.service <<"UNIT"
[Unit]
Description=AWS KeepAlive Unified v2 (Tokyo)
After=network-online.target
Wants=network-online.target
[Service]
ExecStart=/opt/aws_keepalive_unified.sh
Restart=always
User=root
[Install]
WantedBy=multi-user.target
UNIT

cat >/etc/logrotate.d/aws_keepalive_unified <<"ROTATE"
/var/log/aws_keepalive_unified.log {
    weekly
    rotate 1
    compress
    missingok
    notifempty
    create 644 root root
    postrotate
        systemctl restart aws-keepalive-unified >/dev/null 2>&1 || true
    endscript
}
ROTATE

systemctl daemon-reload
systemctl enable --now aws-keepalive-unified
echo "✅ Cài đặt hoàn tất! Kiểm tra log:"
echo "   sudo tail -n 20 /var/log/aws_keepalive_unified.log"
