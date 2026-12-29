import { readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

const DIR = join(process.cwd(), "supabase", "email-templates");

// Each template must use the Supabase variable that makes the email work.
const REQUIRED: Record<string, string[]> = {
  "confirm-signup.html": ["{{ .ConfirmationURL }}"],
  "invite-user.html": ["{{ .ConfirmationURL }}", "{{ if .Data.role }}"],
  "magic-link.html": ["{{ .ConfirmationURL }}", "{{ .Token }}"],
  "reset-password.html": ["{{ .ConfirmationURL }}"],
  "change-email.html": ["{{ .ConfirmationURL }}", "{{ .NewEmail }}"],
  "reauthentication.html": ["{{ .Token }}"],
};

describe("Supabase email templates", () => {
  for (const [file, variables] of Object.entries(REQUIRED)) {
    it(`${file} uses its variables, is bilingual and has a dashboard note`, () => {
      const html = readFileSync(join(DIR, file), "utf8");
      for (const variable of variables) expect(html, variable).toContain(variable);
      expect(html).toMatch(/<!-- Dashboard: Authentication → Email Templates → .+ -->/);
      expect(html).toContain('lang="am"');
      expect(html).toContain("<!DOCTYPE html>");
    });

    it(`${file} has no broken placeholders and stays under Supabase's size limit`, () => {
      const html = readFileSync(join(DIR, file), "utf8");
      expect(html).not.toMatch(/<no value>/);
      expect(html).not.toMatch(/\{\{ *\.(?!ConfirmationURL|Token|NewEmail|Data\.role|Email|SiteURL)/);
      expect(Buffer.byteLength(html, "utf8")).toBeLessThan(50_000);
    });
  }
});
