import { AccessMessage } from "@/components/access-message";
import { LoadingPointsSection, ProductsSection, RegisterSection, StatusSection } from "@/components/seller/seller-sections";
import { getCurrentUser } from "@/lib/auth-guard";
import { loadOwnLoadingPoints, loadOwnProducts, loadOwnSeller } from "@/lib/data/seller";

// Never prerender: the answer depends on who is signed in.
export const dynamic = "force-dynamic";

export default async function Page() {
  const user = await getCurrentUser();
  if (!user) return <AccessMessage code="AUTH_REQUIRED" />;

  // Row-level security means each seller only ever receives their own rows.
  const seller = await loadOwnSeller();
  if (!seller) return <RegisterSection />;
  if (seller.status !== "verified") return <StatusSection seller={seller} />;

  const [products, points] = await Promise.all([loadOwnProducts(), loadOwnLoadingPoints()]);
  return (
    <div className="space-y-8">
      <StatusSection seller={seller} />
      <ProductsSection products={products} />
      <LoadingPointsSection points={points} />
    </div>
  );
}
