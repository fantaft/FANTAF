import type { Metadata, Viewport } from "next";
import "./globals.css";
import { theme } from "@/lib/theme";

export const metadata: Metadata = {
  title: { default: "FANTAF", template: "%s · FANTAF" },
  description: "Construction materials with transport",
  manifest: "/manifest.webmanifest",
  applicationName: "FANTAF",
};

export const viewport: Viewport = {
  themeColor: theme.charcoal,
  width: "device-width",
  initialScale: 1,
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className="h-full antialiased">
      <body className="min-h-full flex flex-col">{children}</body>
    </html>
  );
}
