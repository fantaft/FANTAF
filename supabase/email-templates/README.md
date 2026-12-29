# FANTAF email templates (Supabase Auth)

These six emails are sent automatically by Supabase. Each file is a complete email: English first, then Amharic,
with a dark-mode version, a preview line for inboxes, and security notes.

## Where to paste each one (Supabase dashboard, browser only)

1. Supabase → **Authentication** → **Email Templates**.
2. Click the template name in the list (table below).
3. **Subject heading**: paste the subject from the table.
4. **Message body**: delete what is there, then paste the whole file content.
5. Click **Save changes**. Repeat for each template.

To copy a file: open it on GitHub (`supabase/email-templates/<file>`), click **Raw**, select all, copy.

| Dashboard template | File | Subject line |
|---|---|---|
| Confirm sign up | `confirm-signup.html` | Confirm your FANTAF account · የFANTAF መለያዎን ያረጋግጡ |
| Invite user | `invite-user.html` | You are invited to FANTAF · ወደ FANTAF ተጋብዘዋል |
| Magic link | `magic-link.html` | Your FANTAF sign-in link · የFANTAF መግቢያ ሊንክ |
| Reset password | `reset-password.html` | Reset your FANTAF password · የFANTAF የይለፍ ቃልዎን ይቀይሩ |
| Change email address | `change-email.html` | Confirm your new email address · አዲሱን ኢሜይል ያረጋግጡ |
| Reauthentication | `reauthentication.html` | Your FANTAF confirmation code · የFANTAF ማረጋገጫ ኮድ |

If the dashboard shows other templates (for example for two-factor changes), tell us the name and we will add one.

## Features

- Bilingual: English and Amharic, in one email.
- Responsive: fits phones; a single column on small screens.
- Dark mode: follows the reader's phone setting.
- Inbox preview line, a plain link under every button, and a short expiry or security note.
- Invite email shows the account role (`{{ .Data.role }}`, set when the admin creates the account).
- One-time codes (`{{ .Token }}`) in the magic-link and reauthentication emails.

## Editing

Edit the text and layout in `scripts/email-templates.mjs`, then run `npm run email:build`.
`npm run email:check` fails if the files are out of date. Do not edit the `.html` files by hand.
