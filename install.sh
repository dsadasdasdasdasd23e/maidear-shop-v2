#!/bin/bash

DOMAIN=$1
APP_DIR="/root/maidear-shop"

echo ">>> 1/7 system packages"
apt update && apt install -y python3 python3-venv python3-pip nginx curl

echo ">>> 2/7 copying code"
cp -r . $APP_DIR
cd $APP_DIR

echo ">>> 3/7 env"
if [ ! -f ".env" ]; then
    cp .env.example .env
fi

echo ">>> 4/7 venv"
python3 -m venv venv
source venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt

echo ">>> 5/7 systemd"

cat > /etc/systemd/system/maidear-shop.service <<EOF
[Unit]
Description=Maidear Shop FastAPI
After=network.target

[Service]
WorkingDirectory=$APP_DIR
ExecStart=$APP_DIR/venv/bin/uvicorn main:app --host 127.0.0.1 --port 8000
Restart=always
User=root

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable maidear-shop
systemctl restart maidear-shop

echo ">>> 6/7 nginx"

cat > /etc/nginx/sites-available/maidear <<EOF
server {
    listen 80;
    server_name $DOMAIN www.$DOMAIN;

    root $APP_DIR;

    location / {
        try_files \$uri \$uri/ /index.html;
    }

    location /api/ {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
    }
}
EOF

ln -sf /etc/nginx/sites-available/maidear /etc/nginx/sites-enabled/maidear

nginx -t && systemctl restart nginx

echo ">>> 7/7 DONE"
echo "Site: http://$DOMAIN"