# Turning on the wedding gallery

The invitation works on its own. The gallery, where guests post photos and videos after the wedding, needs a free Supabase project to store the files. Setup takes about 10 minutes and is done once.

## 1. Create the project
1. Go to supabase.com and sign up (the couple's or a trusted person's account).
2. Choose **New project**, give it any name, pick the region closest to Nigeria, and set a database password. Save the password somewhere safe.

## 2. Create the couple's login
1. Open **Authentication > Users > Add user > Create new user**.
2. Enter the couple's email and a strong password. Tick **Auto confirm user**.
3. Open **Authentication > Sign In / Providers** (older dashboards: Settings) and turn **off** "Allow new users to sign up". This stops strangers making accounts.

## 3. Set the wedding code and run the setup script
1. Open `supabase-setup.sql` and find the two lines marked `CHANGE ME`.
2. Replace the first with the code guests will type (for example `Sandra2027`), and the second with the couple's login email, in lower case.
3. In Supabase open **SQL Editor > New query**, paste the whole file and press **Run**. It should say "Success".

## 4. Connect the website
1. In Supabase open **Project Settings > API**.
2. Copy the **Project URL** and the **anon public** key.
3. In `index.html`, find the `supabase` setting near the top of the script and paste them in:

```
supabase: { url: "https://xxxx.supabase.co", anonKey: "eyJ..." , bucket: "wedding-gallery", maxVideoMB: 50 },
```

The anon key is meant to be public. The rules in the setup script are what keep the gallery safe.

## 5. Try it
- Open the site address followed by `#gallery` to see the gallery now.
- Upload a photo with the wedding code, then open `#couple`, choose **Gallery posts**, sign in, and approve it.

## Good to know
- The invitation changes into the gallery at midnight (Nigeria time) when the date becomes the day after the wedding.
- RSVP replies are saved in the same project. Only the couple can read them: open `#couple`, choose **RSVPs**, and sign in. The setup script also covers RSVPs, and it is safe to run again if you already ran it.
- To let guests send their RSVP to the couple on WhatsApp too, put the couple's number in `coupleWhatsApp` in `index.html` (digits only, with country code, for example `2348012345678`).
- Guests need the wedding code to post. Posts only show after the couple approves them.
- Free Supabase projects pause after a week with no activity. If the gallery shows an error, open the project in Supabase and press **Restore**. Visiting the gallery now and then keeps it awake, or the paid plan avoids pausing.
- The free plan holds 1 GB. Photos are shrunk before upload. Videos can be up to 50 MB each.
- Anyone with the code can upload files that wait unseen until approved. Delete unapproved posts you do not want and they are removed from storage too.
