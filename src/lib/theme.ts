// Single source of colours for FANTAF (PLAN.md section 9).
// tests/unit/theme.test.ts checks that src/app/globals.css uses the same values.
export const theme = {
  primary: "#EA580C", // safety orange
  charcoal: "#1F2937", // dark surfaces
  accent: "#2563EB", // steel blue
  background: "#F4F4F5", // concrete grey
  success: "#16A34A",
  warning: "#D97706",
  danger: "#DC2626",
} as const;

export type ThemeColour = keyof typeof theme;
