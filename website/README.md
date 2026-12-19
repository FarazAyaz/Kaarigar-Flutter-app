# Kaarigar Website

Static one-page product website for **Kaarigar** (HTML, CSS, and vanilla JavaScript — no build step required).

## Folder Structure

- `index.html` — One-page semantic HTML structure and SEO/Open Graph metadata
- `styles.css` — Responsive Kaarigar brand styles (`#0F766E`, `#F59E0B`, `#0F172A`, `#F8FAFC`)
- `script.js` — Mobile nav, Customer/Worker journey toggle, screenshot filters, lightbox, and APK button config
- `assets/favicon.svg` — Kaarigar vector favicon
- `assets/og-preview.png` — Generic Open Graph preview card (`1200 × 630`)
- `assets/screenshots/*.jpg` — 12 unmodified mobile app screenshots

## Run Locally

```powershell
cd C:\Users\Faraz\Desktop\kaarigar\website
python -m http.server 4173
```

Then open `http://localhost:4173`.

## Configure Android APK Download

Upload a public APK release asset (for example via GitHub Releases), then paste the verified public URL into `APK_DOWNLOAD_URL` at the top of `script.js`. Leave empty to display the Coming Soon modal.

## Publish on GitHub Pages

1. Add `.github/workflows/pages.yml` configured with `path: ./website` (or push `website/` contents to a `gh-pages` branch).
2. In repository **Settings → Pages**, choose **GitHub Actions** (or **Deploy from a branch → `gh-pages` / `(root)`**).
