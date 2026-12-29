import { AccessMessage } from "@/components/access-message";
import { CompanyStatusSection, RegisterCompanySection, SitesSection } from "@/components/customer/customer-sections";
import { getCurrentUser } from "@/lib/auth-guard";
import { loadOwnCompany, loadOwnSites } from "@/lib/data/customer";

// Never prerender: the answer depends on who is signed in.
export const dynamic = "force-dynamic";

export default async function Page() {
  const user = await getCurrentUser();
  if (!user) return <AccessMessage code="AUTH_REQUIRED" />;

  const company = await loadOwnCompany();
  if (!company) return <RegisterCompanySection />;
  const sites = await loadOwnSites();
  return (
    <div className="space-y-8">
      <CompanyStatusSection company={company} />
      {company.status === "verified" && <SitesSection sites={sites} />}
    </div>
  );
}
