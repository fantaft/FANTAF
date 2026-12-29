import { AdminConsole } from "@/components/admin/admin-console";

export default function Layout({ children }: { children: React.ReactNode }) {
  return <AdminConsole>{children}</AdminConsole>;
}
