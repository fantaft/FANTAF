import type { MessageKey } from "@/lib/i18n";

// Sidebar of the Super Admin console. Each group is a section, like the account admin screens of other platforms.
// Pages that are not built yet show a "Coming in a later step" message.
export const ADMIN_NAV: { group: MessageKey; links: { href: string; label: MessageKey }[] }[] = [
  { group: "console.account", links: [{ href: "/", label: "console.overview" }] },
  {
    group: "console.users",
    links: [
      { href: "/requests", label: "console.requests" },
      { href: "/companies", label: "nav.companies" },
      { href: "/sellers", label: "nav.sellers" },
    ],
  },
  {
    group: "console.fleet",
    links: [
      { href: "/fleet/vehicles", label: "console.vehicles" },
      { href: "/fleet/owners", label: "console.owners" },
      { href: "/fleet/drivers", label: "console.drivers" },
    ],
  },
  { group: "console.settings", links: [{ href: "/settings/email-domains", label: "console.emailDomains" }] },
  { group: "console.billing", links: [{ href: "/payments", label: "nav.payments" }] },
  { group: "console.content", links: [{ href: "/content", label: "console.content" }] },
  { group: "console.security", links: [{ href: "/security", label: "console.security" }] },
  { group: "console.reports", links: [{ href: "/reports", label: "console.reports" }] },
];
