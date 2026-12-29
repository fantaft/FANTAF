import { AccessMessage } from "@/components/access-message";
import { ComingSoon } from "@/components/admin/coming-soon";
import { checkPermission } from "@/lib/auth-guard";

// Never prerender: the answer depends on who is signed in.
export const dynamic = "force-dynamic";

export default async function Page() {
  const access = await checkPermission("fleet.manage");
  if (!access.ok) return <AccessMessage code={access.code} />;
  return <ComingSoon title="fleet.drivers.title" />;
}
