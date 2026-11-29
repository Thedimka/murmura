# Deploying to bestusability.com/murmura

This folder contains the Murmura landing page ready for deployment.

## Quick Deploy Methods

### Option 1: FTP/SFTP Upload
1. Connect to your bestusability.com hosting via FTP/SFTP
2. Navigate to your web root (usually `public_html` or `www`)
3. Create a `murmura` folder
4. Upload `index.html` to `public_html/murmura/`
5. Access at: https://bestusability.com/murmura

### Option 2: cPanel File Manager
1. Log into your cPanel
2. Open File Manager
3. Navigate to `public_html`
4. Create folder: `murmura`
5. Upload `index.html`
6. Done!

### Option 3: Command Line (SSH)
```bash
# If you have SSH access to your server:
scp index.html user@bestusability.com:/path/to/public_html/murmura/

# Or using rsync:
rsync -avz index.html user@bestusability.com:/path/to/public_html/murmura/
```

### Option 4: Git Deploy
```bash
# From this repository:
git add website/
git commit -m "Add Murmura landing page"
git push origin master

# Then on your server, pull the changes
```

## Post-Deployment Checklist

- [ ] Verify page loads at https://bestusability.com/murmura
- [ ] Test all navigation links
- [ ] Check mobile responsiveness
- [ ] Verify dark/light mode switching
- [ ] Test GitHub links work correctly

## Custom Domain Setup (Optional)

If you want to use a subdomain like `murmura.bestusability.com`:

1. Add DNS A record: `murmura.bestusability.com` → your server IP
2. Configure virtual host/site in your hosting panel
3. Point document root to the website folder

## Need Help?

If you need specific deployment assistance:
1. What hosting provider? (GoDaddy, Bluehost, DigitalOcean, etc.)
2. Do you have cPanel access?
3. Do you have FTP credentials?
4. Do you have SSH access?

Share the details and I can provide exact steps for your setup!
