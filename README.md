# BowCount: cheer choreography website

A website for cheer coaches: formations on the mat, skills on every count, music editing, count sheets, routine length and mat size. Coaches make their own accounts. Their routines and music are saved in the cloud and open on any phone, tablet or computer. Share links let athletes and parents view a routine with no account.

It also works offline once loaded, and people can add it to their home screen like an app.

## What's in this folder

| File | What it is |
|---|---|
| `index.html` | The whole app |
| `config.js` | Your Supabase address and key (you fill this in) |
| `supabase/schema.sql` | Database and file storage setup (run once) |
| `sw.js`, `manifest.webmanifest`, icons | Offline support and home-screen icon |
| `brand/` | BowCount logo files (SVG and PNG, colour and white, plus a 1024px app icon) for posters, social media and app stores |

## Setup (about 15 minutes)

### 1. Create the cloud project

1. Sign up at [supabase.com](https://supabase.com) and click **New project**. The Free plan is fine to start.
2. Pick a name, a database password (save it somewhere) and the region closest to you (for example Singapore).

### 2. Create the database

1. In your project, open **SQL Editor** → **New query**.
2. Open `supabase/schema.sql`, copy everything, paste it in and click **Run**. You should see "Success".

This creates the routines table, share links, and two file areas for music. Each coach can only see and change their own routines and music.

### 3. Set up sign-in

1. Go to **Authentication** → **Sign In / Providers** → **Email**.
2. Turn **off** "Confirm email" so coaches can sign up straight away with an email and password.
   - Why: Supabase's built-in email service is only for testing and only sends to people on your Supabase team. With confirmation off, sign-up needs no emails at all.
   - Later, if you want confirmation emails and the "Email me a sign-in link" button to work for everyone, add an email service such as Resend, Brevo or Amazon SES under **Authentication** → **Emails** → **SMTP Settings**.
3. Go to **Authentication** → **URL Configuration**. Set **Site URL** to your website address (you'll get it in step 5) and add the same address under **Redirect URLs**.

### 4. Connect the website to your project

1. Go to **Project Settings** → **API keys** (or **Data API**).
2. Copy the **Project URL** and the **anon / publishable** key.
3. Open `config.js` and paste them in:

```js
window.EIGHTCOUNT_CONFIG = {
  supabaseUrl: "https://YOUR-PROJECT.supabase.co",
  supabaseAnonKey: "YOUR-ANON-KEY"
};
```

The anon key is meant to be public: the rules from step 2 decide what each person can see. Never put the **service_role** / secret key in this file.

### 5. Put the website online

Any static host works. The easiest:

- **Netlify Drop:** go to [app.netlify.com/drop](https://app.netlify.com/drop) and drag this whole folder onto the page. You get a link straight away, and you can add your own domain later.
- **Others:** Cloudflare Pages, Vercel or GitHub Pages. Upload the folder as-is; there's no build step.

Then go back to step 3 and put your new website address in **Site URL** and **Redirect URLs**.

### 6. Check it works

1. Open your website. The sign-in page appears: tap **Create account**, enter your name, email and a password.
2. Load a song in **Music**, then open **Setup**. It should say the music is in the cloud.
3. Open the website on another device, sign in with the same account and check that your routine and music are there.
4. In **Setup**, tap **Create share link**, then open the link in a private browser window. You should see the routine read-only, with music.

## Your admin dashboard

See how many people have signed up and who is using BowCount.

1. Sign up on your website with your own email.
2. In Supabase, open **SQL Editor → New query** and run this, with your email:

```sql
insert into public.admins (user_id) select id from auth.users where email = 'you@example.com';
```

3. Reload your website. Tap your name at the top, then **Open admin dashboard** (or go to `your-site/#admin`).

The dashboard shows total sign-ups, new sign-ups this week and month, active users, routines saved, share links, a 30-day sign-up chart and a searchable user list you can download as CSV. Only accounts in the `admins` table can see it: the database refuses everyone else.

If you set up BowCount before this feature, run the whole `supabase/schema.sql` again. It is safe to re-run.

## Automatic updates from GitHub (upload once)

Once this is set up, you only update GitHub. Netlify redeploys the website by itself, and any new database change is applied to Supabase by itself.

**Netlify (website):** in Netlify open your site, go to **Site configuration → Build & deploy → Continuous deployment → Link repository**, choose **GitHub**, then pick **lumieexy/bowcount** and branch **main**. Leave the build command empty and set the publish directory to `.`. `netlify.toml` already holds these settings. Every push to `main` now updates bowcount.netlify.app within about a minute.

**Supabase (database):** the workflow in `.github/workflows/supabase.yml` applies new files in `supabase/migrations/` to your database.
1. In Supabase, click **Connect** at the top of your project and copy the **Session pooler** connection string (it starts with `postgresql://postgres.`). Leave `[YOUR-PASSWORD]` in it as it is.
2. In GitHub, open the repo, then go to **Settings → Secrets and variables → Actions → New repository secret**. Add two secrets: `SUPABASE_DB_URL` with that connection string, and `SUPABASE_DB_PASSWORD` with your database password (reset it under **Project Settings → Database** if you don't know it).
3. Open the **Actions** tab, choose **Update Supabase database**, and click **Run workflow** once to check it works.

To change the database later, add a new file in `supabase/migrations/` named like `20270115093000_add_attendance.sql`. Never edit old migration files.

## Make the emails say BowCount

**Change the wording:** in Supabase go to **Authentication → Emails → Templates**. For each template, set the subject and paste in the matching file from `supabase/emails/`:

| Template | Subject | File |
|---|---|---|
| Confirm signup | Confirm your BowCount account | `confirm-signup.html` |
| Magic link | Your BowCount sign-in link | `magic-link.html` |
| Reset password | Reset your BowCount password | `reset-password.html` |

**Change the sender name from "Supabase Auth":** this needs your own email sender (custom SMTP). Supabase's built-in sender also only delivers to members of your Supabase team and only a few emails an hour, so you need this before opening sign-ups to the public.
1. Sign up for an email service such as Resend (resend.com) or Brevo (brevo.com). Both have free plans.
2. Verify a sending address. Resend needs a domain you own (for example bowcount.com).
3. In Supabase go to **Authentication → Emails → SMTP Settings**, turn on **Enable custom SMTP**, and enter the host, port, username and password from that service. Set **Sender name** to `BowCount` and **Sender email** to your verified address, for example `hello@bowcount.com`.

**No emails at all (simplest):** go to **Authentication → Sign In / Providers → Email** and turn off **Confirm email**. New coaches are signed in straight after creating an account. Anyone could sign up with an email they don't own, but password reset and sign-in links still need email.

## Reviews, ideas and bug reports

Coaches can send feedback from their profile name (the account button) or from **Setup → Tell us what you think**.

1. **Turn it on:** run `supabase/feedback.sql` in the Supabase **SQL Editor**. Every message is then saved and shown on your admin dashboard under **Feedback**.
2. **Get it by email too:** open `config.js` and type your email address between the quotes after `feedbackEmail:`. Upload the site again. Emails are sent through FormSubmit (formsubmit.co), which is free.
3. **The first time someone sends feedback,** FormSubmit emails you an **Activate form** link. Tap it once. After that, every review arrives in your inbox. The first message goes to your dashboard either way.

## Free plan limits to know

- **1 GB** of file storage in total (roughly 200+ songs) and **50 MB** per music file. Long edited mixes are saved in a smaller format automatically when they would be over the limit.
- **500 MB** database (plenty: routines are small).
- **Free projects pause after 1 week with no activity.** Resume the project from the Supabase dashboard, or upgrade to the Pro plan to stop pausing.

Check [supabase.com/pricing](https://supabase.com/pricing) for current limits.

## Updating the app

When you change any file, also change `const V = 'eightcount-v1'` at the top of `sw.js` (for example to `eightcount-v2`) and upload again. This makes phones pick up the new version instead of the saved offline copy.

## How data is kept

- **Signed in:** routines are saved on the device and in the cloud, and the newest version wins when two devices disagree. Music is stored privately in each coach's own folder.
- **Not signed in:** everything stays on that device only. Coaches can still save a routine file (.zip with the music) and open it anywhere.
- **Signing out** removes that coach's routines from the device (useful on shared team iPads). Everything stays in their account.
- **Share links:** anyone with the link can view that routine and save their own copy. Links can't be guessed or listed, and **Stop sharing** turns the link off and removes its music copy.

## Turning it into iPhone and Android apps later

This website can be wrapped as native apps with [Capacitor](https://capacitorjs.com) without rewriting it. You'll need an Apple Developer account and a Mac with Xcode for iPhone, and a Google Play developer account for Android.
