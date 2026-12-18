# Setup guide (about 30 minutes, no coding)

## 1. Supabase (database + logins)
1. Go to supabase.com, sign up, click **New project**. Pick a region close to Pakistan (e.g. Singapore/Mumbai), set a database password, wait ~2 min.
2. Open `supabase-setup.sql`. **Change `you@example.com` on the LAST line to your own email.**
3. In Supabase: **SQL Editor > New query**, paste the whole file, click **Run**. It should say "Success".
4. Click **Connect** at the top of your project (or Settings > API Keys) and copy the **Project URL** and the **Publishable key** (starts with `sb_publishable_`).
5. Open `config.js` and paste both values in place of the placeholders.
6. **Authentication > Providers > Email**: keep it enabled. (Keep "Confirm email" ON for safety; owners must confirm their email once.)

## 2. Vercel (the website)
1. Put this folder on GitHub (github.com > New repository > "uploading an existing file", drag all files here), then on vercel.com click **Add New > Project** and import it. No settings need changing. Click **Deploy**.
   (Or install the Vercel CLI and run `vercel` inside this folder.)
2. You get an address like `https://your-project.vercel.app`.
3. In Supabase: **Authentication > URL Configuration > Site URL**: paste that address.
4. Later you can attach your own domain in Vercel > Settings > Domains.

## 3. Using it
1. Open `https://your-project.vercel.app/admin`, click **Create account** with the email you put in the SQL file, confirm the email, log in.
2. **Add restaurant**: name, web address word (e.g. `karachi-grill`), owner's email, theme (20 choices).
3. Click **QR code** on that restaurant and print it. It points to `/r/karachi-grill`.
4. The owner opens `/r/karachi-grill/kitchen`, clicks **Create account** with the registered email, confirms it, and logs in. They add dishes (max 100), photos, mark items out of stock, and see orders live.
5. Repeat step 2 for every new restaurant you sell to.

## Security notes
- Passwords are handled by Supabase Auth. Customers can never open the kitchen or admin screens: the database itself blocks it.
- Order prices are calculated in the database, so customers cannot change them.
- The publishable key in config.js is meant to be public.

## Not included yet (needs your accounts first)
- Online payments (Safepay / PayFast / JazzCash / Easypaisa merchant account needed)
- WhatsApp/SMS promotions (Meta WhatsApp Business account or an SMS provider needed)
For now, use the **Customers > Export CSV** button for promotions.
