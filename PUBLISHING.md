# Publishing SealWatch to CurseForge (Automated via GitHub)

This repo is pre-configured with `.pkgmeta` and `.github/workflows/release.yml` using **BigWigsMods/packager**, which supports **WoW: Forever** (`Interface: 16001`). Once connected, pushing a git tag (like `v1.0.0`) automatically builds the addon zip, creates a GitHub Release, and uploads it to CurseForge.

---

## Step 1: Push this project to GitHub

1. Create a new public repository on GitHub named `SealWatch` (under your GitHub account, e.g., `rhutch1010/SealWatch`).
2. Initialize git and push this folder to GitHub:
   ```powershell
   git init
   git add .
   git commit -m "Initial SealWatch release"
   git branch -M main
   git remote add origin https://github.com/<YOUR-GITHUB-USERNAME>/SealWatch.git
   git push -u origin main
   ```

---

## Step 2: Create your CurseForge project (First-time setup)

1. Go to **[CurseForge Authors Console](https://authors.curseforge.com/)** and sign in.
2. Click **Create Project** -> choose **World of Warcraft** -> **Addons**.
3. Fill in:
   - **Name:** `SealWatch`
   - **Summary:** `Tracks your active Paladin Seal and Unsealed Wrath Echo stacks in combat.`
   - **Category:** `Combat` (or `Class - Paladin`)
   - **License:** `MIT License` (matches `LICENSE` in this repo)
4. After creating the project, open your project's overview page and copy the **Project ID** (a numeric ID shown on the right-hand sidebar, e.g. `1234567`).

> **Note for your very first CurseForge release:** CurseForge requires at least one uploaded file before a new project can be reviewed and published. Automated GitHub Actions can upload that first file directly once Step 3 and Step 4 are done!

---

## Step 3: CurseForge Project ID in `SealWatch.toc`

`SealWatch.toc` is already configured with `## X-Curse-Project-ID: 1852091`. Keep the CurseForge repository webhook **disabled** so GitHub Actions (`BigWigsMods/packager@v2`) is the sole uploader and does not conflict with duplicate webhook builds.

---

## Step 4: Add your CurseForge API Token to GitHub Secrets

1. On CurseForge, go to **[API Tokens](https://legacy.curseforge.com/account/api-tokens)** (or via CurseForge Authors Console -> Account Settings -> API Tokens).
2. Generate a new token (give it a label like `SealWatch GitHub Actions`) and copy it.
3. On your GitHub repository page, go to **Settings -> Secrets and variables -> Actions**.
4. Click **New repository secret**:
   - **Name:** `CF_API_KEY`
   - **Value:** *(paste your CurseForge API token)*
5. Click **Add secret**.

---

## Step 5: Publish a Release!

Whenever you're ready to release a new version, create and push a version tag:

```powershell
git tag v1.0.0
git push origin v1.0.0
```

GitHub Actions will automatically:
1. Run `BigWigsMods/packager@v2`
2. Replace `@project-version@` in `SealWatch.toc` with `v1.0.0`
3. Package only the clean addon files into `SealWatch-v1.0.0.zip`
4. Tag it for **WoW: Forever** (from `## Interface: 16001`)
5. Upload it to both **GitHub Releases** and **CurseForge**!

You can watch the build live under the **Actions** tab on your GitHub repository.
