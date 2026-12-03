import type { Config } from "tailwindcss";

const config: Config = {
    darkMode: "class",
    content: [
        "./app/**/*.{js,ts,jsx,tsx,mdx}",
        "./components/**/*.{js,ts,jsx,tsx,mdx}",
    ],
    theme: {
        extend: {
            colors: {
                primary: "#2d6a4f", // Forest
                "primary-light": "#40916c",
                "primary-dark": "#1b4332", // Deep forest
                forest: "#1b4332",
                sage: { DEFAULT: "#95b8a3", 50: "#f1faf3", 100: "#d8f3dc", 200: "#b7e4c7", 300: "#95d5b2" },
                moss: "#52796f",
                earth: "#b5651d",
                sand: "#fbf8ef",
                "background-light": "#f6f8f5",
                "background-dark": "#1a1c1a",
                "surface-light": "#ffffff",
                "surface-dark": "#232624",
                "sidebar-light": "#1b4332",
                "sidebar-dark": "#14301f",
                "text-light": "#1f2d26",
                "text-dark": "#e8ebe9",
                line: "#e6ece8", // subtle border
                ink: { DEFAULT: "#1f2d26", soft: "#5b6b62", faint: "#8a9a91" },
                "accent-blue": "#5b7c99",
                "accent-purple": "#7d6b91",
                "accent-orange": "#dda15e",
            },
            fontFamily: {
                sans: ["var(--font-inter)", "-apple-system", "BlinkMacSystemFont", "Segoe UI", "Helvetica Neue", "Arial", "sans-serif"],
                display: ["var(--font-inter)", "-apple-system", "BlinkMacSystemFont", "Segoe UI", "Helvetica Neue", "Arial", "sans-serif"],
                serif: ["var(--font-inter)", "-apple-system", "BlinkMacSystemFont", "Segoe UI", "Helvetica Neue", "Arial", "sans-serif"],
            },
            boxShadow: {
                soft: '0 1px 2px rgba(27,67,50,0.04), 0 8px 24px -12px rgba(27,67,50,0.12)',
                glow: '0 0 15px rgba(47, 93, 72, 0.3)',
            }
        },
    },
    plugins: [],
};
export default config;
