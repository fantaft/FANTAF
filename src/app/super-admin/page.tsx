import Link from "next/link";
import { AccessMessage } from "@/components/access-message";
import { checkPermission } from "@/lib/auth-guard";
import { t, type MessageKey } from "@/lib/i18n";

// Never prerender: the answer depends on who is signed in.
export const dynamic = "force-dynamic";

// Account profile of the Super Admin console (same idea as the account screen of an admin center).
export default async function Page() {
  const access = await checkPermission("portal.super_admin");
  if (!access.ok) return <AccessMessage code={access.code} />;

  return (
    <div className="mx-auto max-w-4xl space-y-6">
      <h1 className="text-2xl font-bold text-charcoal">{t("console.profileTitle")}</h1>
      <section className="overflow-hidden rounded-lg bg-white shadow-sm ring-1 ring-black/5">
        <h2 className="border-b border-black/10 bg-[#f4f6f8] px-6 py-3 text-base font-bold">{t("console.basic")}</h2>
        <dl className="divide-y divide-black/10">
          <Row label="console.accountNameLabel" value={t("console.accountName")} />
          <Row label="console.aliasLabel" value={t("console.alias")} />
          <Row label="console.roleLabel" value={t("console.superAdmin")} />
          <Row label="console.emailDomains" value={t("domains.intro")} href="/settings/email-domains" />
          <Row label="nav.payments" value={t("console.billing")} href="/payments" />
        </dl>
      </section>
    </div>
  );
}

function Row({ label, value, href }: { label: MessageKey; value: string; href?: string }) {
  return (
    <div className="grid gap-2 px-6 py-4 sm:grid-cols-[220px_1fr_auto] sm:items-start">
      <dt className="text-sm text-charcoal/70">{t(label)}</dt>
      <dd className="font-semibold text-charcoal">{value}</dd>
      {href && (
        <Link href={href} className="text-sm font-semibold text-primary underline underline-offset-4">
          {t("console.edit")}
        </Link>
      )}
    </div>
  );
}
