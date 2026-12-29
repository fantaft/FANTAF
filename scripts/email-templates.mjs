// Builds the six FANTAF email templates for Supabase Auth (Authentication → Email Templates).
// Run: npm run email:build (writes supabase/email-templates/*.html). npm run email:check fails if the files are stale.
// Each template is bilingual (English, then Amharic) and uses Supabase's Go template variables, e.g. {{ .ConfirmationURL }}.
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const OUT = join(dirname(fileURLToPath(import.meta.url)), "..", "supabase", "email-templates");

const C = {
  primary: "#EA580C",
  charcoal: "#1F2937",
  page: "#F5F5F4",
  card: "#FFFFFF",
  text: "#1F2937",
  muted: "#6B7280",
  soft: "#FFF7ED",
};
const FONT = "Arial, 'Noto Sans Ethiopic', 'Nyala', sans-serif";

// Text in both languages, shown one after the other.
function pair(en, am) {
  return `<p class="text" style="margin:0 0 12px;font:16px/1.6 ${FONT};color:${C.text};">${en}</p>
<p class="text" lang="am" style="margin:0 0 24px;font:16px/1.7 ${FONT};color:${C.muted};">${am}</p>`;
}

function button(label, url) {
  return `<table role="presentation" align="center" cellpadding="0" cellspacing="0" style="margin:8px auto 8px;">
<tr><td bgcolor="${C.primary}" style="border-radius:8px;">
<a href="${url}" target="_blank" style="display:inline-block;padding:14px 30px;font:700 16px/1 ${FONT};color:#FFFFFF;text-decoration:none;border-radius:8px;">${label}</a>
</td></tr></table>`;
}

function fallbackLink(url) {
  return `<p class="muted" style="margin:16px 0 24px;font:13px/1.5 ${FONT};color:${C.muted};word-break:break-all;">
If the button does not work, copy this link into your browser:<br>
<a href="${url}" style="color:${C.primary};">${url}</a></p>`;
}

function codeBox(code) {
  return `<div style="margin:8px 0 24px;padding:18px;border:2px dashed ${C.primary};border-radius:10px;background:${C.soft};text-align:center;">
<span style="font:700 34px/1 'Courier New', monospace;letter-spacing:.35em;color:${C.charcoal};">${code}</span>
</div>`;
}

function notice(en, am) {
  return `<div class="box" style="margin:24px 0 0;padding:16px 18px;border-left:4px solid ${C.primary};background:${C.soft};border-radius:6px;">
<p class="text" style="margin:0 0 8px;font:600 14px/1.5 ${FONT};color:${C.text};">${en}</p>
<p class="muted" lang="am" style="margin:0;font:14px/1.6 ${FONT};color:${C.muted};">${am}</p>
</div>`;
}

function layout({ title, preheader, body }) {
  return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="x-apple-disable-message-reformatting">
<meta name="color-scheme" content="light dark">
<meta name="supported-color-schemes" content="light dark">
<title>${title}</title>
<style>
  body { margin: 0; padding: 0; background: ${C.page}; }
  @media (prefers-color-scheme: dark) {
    .page { background: #111827 !important; }
    .card { background: #1F2937 !important; }
    .text { color: #F3F4F6 !important; }
    .muted { color: #9CA3AF !important; }
    .box { background: #111827 !important; }
  }
  @media only screen and (max-width: 620px) {
    .card { width: 100% !important; border-radius: 0 !important; }
    .pad { padding: 24px 20px !important; }
  }
</style>
</head>
<body>
<div style="display:none;max-height:0;overflow:hidden;opacity:0;mso-hide:all;">${preheader}</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" class="page" style="background:${C.page};">
<tr><td align="center" style="padding:28px 12px;">
<table role="presentation" width="600" cellpadding="0" cellspacing="0" class="card" style="width:600px;max-width:600px;background:${C.card};border-radius:12px;overflow:hidden;">
  <tr><td style="background:${C.charcoal};padding:20px 32px;">
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr>
      <td style="font:700 22px/1 ${FONT};letter-spacing:.12em;color:#FFFFFF;">FANTAF</td>
      <td align="right" style="font:13px/1 ${FONT};color:#D1D5DB;">Construction materials with transport</td>
    </tr></table>
  </td></tr>
  <tr><td style="height:4px;background:${C.primary};font-size:0;line-height:0;">&nbsp;</td></tr>
  <tr><td class="pad" style="padding:36px 32px 12px;">
${body}
  </td></tr>
  <tr><td class="pad" style="padding:8px 32px 30px;border-top:1px solid #E5E7EB;">
    <p class="muted" style="margin:18px 0 6px;font:12px/1.6 ${FONT};color:${C.muted};">
      This email was sent automatically by FANTAF. Please do not reply to it.<br>
      <span lang="am">ይህ ኢሜይል በFANTAF በራስ-ሰር ተልኳል። እባክዎ አይመልሱ።</span>
    </p>
    <p class="muted" style="margin:0;font:12px/1.6 ${FONT};color:${C.muted};">
      If you did not expect this email, you can ignore it. Nothing changes until you use the link.<br>
      <span lang="am">ይህን ኢሜይል ካልጠበቁ ችላ ይበሉት። ሊንኩን እስካልተጠቀሙ ድረስ ምንም አይለወጥም።</span>
    </p>
  </td></tr>
</table>
</td></tr>
</table>
</body>
</html>
`;
}

// One entry per template. `subject` is what goes into the Supabase "Subject" field.
const TEMPLATES = [
  {
    file: "confirm-signup.html",
    dashboard: "Confirm sign up",
    subject: "Confirm your FANTAF account · የFANTAF መለያዎን ያረጋግጡ",
    title: "Confirm your FANTAF account",
    preheader: "Confirm your email address to activate your FANTAF account.",
    body: () => `
<h1 class="text" style="margin:0 0 18px;font:700 24px/1.3 ${FONT};color:${C.text};">Confirm your email</h1>
${pair(
  "Thank you for joining FANTAF. Please confirm your email address to activate your account.",
  "ወደ FANTAF ስለተቀላቀሉ እናመሰግናለን። መለያዎን ለማንቃት ኢሜይል አድራሻዎን ያረጋግጡ።",
)}
${button("Confirm my email", "{{ .ConfirmationURL }}")}
${fallbackLink("{{ .ConfirmationURL }}")}
${notice(
  "Next: set up two-step sign-in with an authenticator app.",
  "ቀጣይ ደረጃ፦ በአውቲንቲኬተር መተግበሪያ ባለ ሁለት ደረጃ መግቢያ ያዘጋጁ።",
)}`,
  },
  {
    file: "invite-user.html",
    dashboard: "Invite user",
    subject: "You are invited to FANTAF · ወደ FANTAF ተጋብዘዋል",
    title: "You are invited to FANTAF",
    preheader: "Your FANTAF account is ready. Accept the invitation to set your password.",
    body: () => `
<h1 class="text" style="margin:0 0 18px;font:700 24px/1.3 ${FONT};color:${C.text};">Welcome to FANTAF</h1>
{{ if .Data.role }}<p class="text" style="margin:0 0 16px;font:16px/1.6 ${FONT};color:${C.text};">
  Your role: <strong>{{ .Data.role }}</strong>
</p>{{ end }}
${pair(
  "An account has been created for you. Accept the invitation to finish setting it up.",
  "መለያ ተፈጥሮልዎታል። ማዋቀሩን ለመጨረስ ግብዣውን ይቀበሉ።",
)}
${button("Accept invitation", "{{ .ConfirmationURL }}")}
${fallbackLink("{{ .ConfirmationURL }}")}
<p class="text" style="margin:24px 0 8px;font:600 15px/1.6 ${FONT};color:${C.text};">Three steps · ሶስት ደረጃዎች</p>
<ol class="text" style="margin:0 0 8px;padding-left:20px;font:15px/1.9 ${FONT};color:${C.text};">
  <li>Accept the invitation and choose a password · ግብዣውን ይቀበሉ እና የይለፍ ቃል ይምረጡ</li>
  <li>Scan the QR code with your authenticator app · የQR ኮዱን በአውቲንቲኬተር መተግበሪያዎ ይቃኙ</li>
  <li>Enter the 6-digit code to finish · ለመጨረስ ባለ 6 አሃዝ ኮዱን ያስገቡ</li>
</ol>
${notice(
  "This invitation link can be used once and expires after a short time.",
  "ይህ የግብዣ ሊንክ አንድ ጊዜ ብቻ ይሰራል እና ለአጭር ጊዜ ብቻ ነው የሚያገለግለው።",
)}`,
  },
  {
    file: "magic-link.html",
    dashboard: "Magic link",
    subject: "Your FANTAF sign-in link · የFANTAF መግቢያ ሊንክ",
    title: "Your FANTAF sign-in link",
    preheader: "Use this link or code to sign in to FANTAF. It works once.",
    body: () => `
<h1 class="text" style="margin:0 0 18px;font:700 24px/1.3 ${FONT};color:${C.text};">Sign in to FANTAF</h1>
${pair(
  "Click the button to sign in. Or type the code below on the sign-in page.",
  "ለመግባት ቁልፉን ይጫኑ። ወይም ከታች ያለውን ኮድ በመግቢያ ገጹ ላይ ያስገቡ።",
)}
${button("Sign in to FANTAF", "{{ .ConfirmationURL }}")}
${fallbackLink("{{ .ConfirmationURL }}")}
<p class="text" style="margin:20px 0 8px;font:600 14px/1.5 ${FONT};color:${C.text};">Your code · ኮድዎ</p>
${codeBox("{{ .Token }}")}
${notice(
  "If you did not ask to sign in, change your password now and contact FANTAF.",
  "ካልጠየቁ የይለፍ ቃልዎን አሁኑኑ ይቀይሩ እና FANTAFን ያነጋግሩ።",
)}`,
  },
  {
    file: "reset-password.html",
    dashboard: "Reset password",
    subject: "Reset your FANTAF password · የFANTAF የይለፍ ቃልዎን ይቀይሩ",
    title: "Reset your FANTAF password",
    preheader: "Choose a new password for your FANTAF account.",
    body: () => `
<h1 class="text" style="margin:0 0 18px;font:700 24px/1.3 ${FONT};color:${C.text};">Reset your password</h1>
${pair(
  "We received a request to reset your password. Choose a new one with the button below.",
  "የይለፍ ቃልዎን ለመቀየር ጥያቄ ደርሶናል። ከታች ባለው ቁልፍ አዲስ ይምረጡ።",
)}
${button("Choose a new password", "{{ .ConfirmationURL }}")}
${fallbackLink("{{ .ConfirmationURL }}")}
${notice(
  "Afterwards, you will confirm with the code from your authenticator app.",
  "ከዚያ በኋላ በአውቲንቲኬተር መተግበሪያዎ ኮድ ያረጋግጣሉ።",
)}
<p class="muted" style="margin:16px 0 0;font:13px/1.6 ${FONT};color:${C.muted};">
  Did not request this? Ignore this email. Your password stays the same.<br>
  <span lang="am">ያልጠየቁት ከሆነ ይህን ኢሜይል ችላ ይበሉ። የይለፍ ቃልዎ አይቀየርም።</span>
</p>`,
  },
  {
    file: "change-email.html",
    dashboard: "Change email address",
    subject: "Confirm your new email address · አዲሱን ኢሜይል ያረጋግጡ",
    title: "Confirm your new email address",
    preheader: "Confirm the new email address for your FANTAF account.",
    body: () => `
<h1 class="text" style="margin:0 0 18px;font:700 24px/1.3 ${FONT};color:${C.text};">Confirm your new email</h1>
<p class="text" style="margin:0 0 16px;font:16px/1.6 ${FONT};color:${C.text};">
  You asked to change your FANTAF sign-in email to <strong>{{ .NewEmail }}</strong>.
</p>
${pair(
  "Confirm the change with the button below. Until then, your old email still works.",
  "ከታች ባለው ቁልፍ ለውጡን ያረጋግጡ። እስከዚያ ድረስ የድሮው ኢሜይልዎ ይሰራል።",
)}
${button("Confirm new email", "{{ .ConfirmationURL }}")}
${fallbackLink("{{ .ConfirmationURL }}")}
${notice(
  "Did not request this? Do not click the button. Contact FANTAF straight away.",
  "ያልጠየቁት ከሆነ ቁልፉን አይጫኑ። ወዲያውኑ FANTAFን ያነጋግሩ።",
)}`,
  },
  {
    file: "reauthentication.html",
    dashboard: "Reauthentication",
    subject: "Your FANTAF confirmation code · የFANTAF ማረጋገጫ ኮድ",
    title: "Your FANTAF confirmation code",
    preheader: "Use this code to confirm it is you.",
    body: () => `
<h1 class="text" style="margin:0 0 18px;font:700 24px/1.3 ${FONT};color:${C.text};">Confirm it is you</h1>
${pair(
  "Enter this code in FANTAF to continue with a sensitive change. The code expires shortly.",
  "ስሜታዊ ለውጥ ለመቀጠል ይህንን ኮድ በFANTAF ያስገቡ። ኮዱ ብዙም ሳይቆይ ያልፍበታል።",
)}
${codeBox("{{ .Token }}")}
${notice(
  "Never share this code. FANTAF staff will never ask for it.",
  "ይህንን ኮድ ለማንም አያጋሩ። የFANTAF ሠራተኞች ፈጽሞ አይጠይቁም።",
)}`,
  },
];

export function buildTemplates() {
  return TEMPLATES.map((template) => ({
    file: template.file,
    content: `<!-- Dashboard: Authentication → Email Templates → ${template.dashboard} -->
<!-- Subject: ${template.subject} -->
` + layout({ title: template.title, preheader: template.preheader, body: template.body() }),
  }));
}

function main() {
  const check = process.argv.includes("--check");
  let stale = [];
  for (const { file, content } of buildTemplates()) {
    const path = join(OUT, file);
    if (check) {
      let current = "";
      try {
        current = readFileSync(path, "utf8");
      } catch {
        current = "";
      }
      if (current !== content) stale.push(file);
    } else {
      writeFileSync(path, content);
      console.log(`wrote supabase/email-templates/${file}`);
    }
  }
  if (check && stale.length > 0) {
    console.error(`Stale email templates (run npm run email:build): ${stale.join(", ")}`);
    process.exit(1);
  }
  if (check) console.log("Email templates are up to date.");
}

if (process.argv[1] === fileURLToPath(import.meta.url)) main();
