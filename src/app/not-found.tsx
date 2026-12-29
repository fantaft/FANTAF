import { AccessMessage } from "@/components/access-message";

export default function NotFound() {
  return (
    <main className="flex min-h-screen items-center justify-center p-6">
      <AccessMessage code="NOT_FOUND" />
    </main>
  );
}
