#!/usr/bin/env bash
# Muzzle Website Deploy Script
# Deploys muzzle.arf.io static site to a PVE LXC or VM
# Usage: curl -fsSL https://raw.githubusercontent.com/damienheiser/muzzle/main/website/install.sh | bash

set -euo pipefail

DOMAIN="muzzle.arf.io"
WEB_ROOT="/var/www/${DOMAIN}"
REPO="https://github.com/damienheiser/muzzle.git"
NGINX_CONF="/etc/nginx/sites-available/${DOMAIN}"

echo "==================================="
echo "  Muzzle Website Installer"
echo "  ${DOMAIN}"
echo "==================================="
echo ""

# Detect OS
if [ -f /etc/debian_version ]; then
    PKG_MANAGER="apt-get"
    echo "[*] Detected Debian/Ubuntu"
elif [ -f /etc/alpine-release ]; then
    PKG_MANAGER="apk"
    echo "[*] Detected Alpine"
else
    echo "[!] Unsupported OS. This script supports Debian/Ubuntu and Alpine."
    exit 1
fi

# Install dependencies
echo "[*] Installing nginx and git..."
if [ "$PKG_MANAGER" = "apt-get" ]; then
    apt-get update -qq
    apt-get install -y -qq nginx git certbot python3-certbot-nginx > /dev/null 2>&1
elif [ "$PKG_MANAGER" = "apk" ]; then
    apk add --no-cache nginx git certbot certbot-nginx > /dev/null 2>&1
fi

# Clone or update repo
echo "[*] Fetching Muzzle website..."
if [ -d "${WEB_ROOT}/.git" ]; then
    cd "${WEB_ROOT}"
    git pull --quiet
else
    rm -rf "${WEB_ROOT}"
    git clone --depth 1 "${REPO}" /tmp/muzzle-repo
    mkdir -p "${WEB_ROOT}"
    cp -r /tmp/muzzle-repo/website/* "${WEB_ROOT}/"
    rm -rf /tmp/muzzle-repo
fi

# Set permissions
chown -R www-data:www-data "${WEB_ROOT}" 2>/dev/null || chown -R nginx:nginx "${WEB_ROOT}" 2>/dev/null || true
chmod -R 755 "${WEB_ROOT}"

# Configure nginx
echo "[*] Configuring nginx for ${DOMAIN}..."
cat > "${NGINX_CONF}" <<NGINX
server {
    listen 80;
    listen [::]:80;
    server_name ${DOMAIN};
    root ${WEB_ROOT};
    index index.html;

    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;

    # Cache static assets
    location ~* \.(css|js|png|jpg|jpeg|gif|ico|svg|woff2?)$ {
        expires 30d;
        add_header Cache-Control "public, immutable";
    }

    # SPA fallback
    location / {
        try_files \$uri \$uri/ /index.html;
    }

    # Block dotfiles
    location ~ /\. {
        deny all;
        return 404;
    }

    # Gzip
    gzip on;
    gzip_types text/html text/css application/javascript application/json;
    gzip_min_length 256;
}
NGINX

# Enable site
if [ "$PKG_MANAGER" = "apt-get" ]; then
    ln -sf "${NGINX_CONF}" /etc/nginx/sites-enabled/
    rm -f /etc/nginx/sites-enabled/default
elif [ "$PKG_MANAGER" = "apk" ]; then
    # Alpine uses conf.d
    cp "${NGINX_CONF}" /etc/nginx/conf.d/${DOMAIN}.conf
fi

# Test and reload nginx
echo "[*] Testing nginx configuration..."
nginx -t

echo "[*] Starting/reloading nginx..."
if command -v systemctl &> /dev/null; then
    systemctl enable nginx
    systemctl reload nginx || systemctl start nginx
else
    rc-update add nginx default 2>/dev/null || true
    nginx -s reload 2>/dev/null || nginx
fi

# SSL (optional - try certbot)
echo ""
echo "[*] Attempting SSL certificate via Let's Encrypt..."
if certbot --nginx -d "${DOMAIN}" --non-interactive --agree-tos --email admin@arf.io --redirect 2>/dev/null; then
    echo "[+] SSL certificate installed!"
else
    echo "[!] SSL setup skipped (DNS may not be configured yet)."
    echo "    Run manually: certbot --nginx -d ${DOMAIN}"
fi

echo ""
echo "==================================="
echo "  Muzzle website deployed!"
echo "  http://${DOMAIN}"
echo "==================================="
echo ""
echo "To update: cd ${WEB_ROOT} && git pull"
echo "To add SSL: certbot --nginx -d ${DOMAIN}"
