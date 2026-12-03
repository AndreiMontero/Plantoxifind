import type { Metadata } from "next";
import { Inter } from "next/font/google";
import "./globals.css";
import AuthLayoutWrapper from "@/components/AuthLayoutWrapper";
import { AuthProvider } from "@/contexts/AuthContext";
import ToastContainer from "@/components/Toast";

const inter = Inter({ subsets: ["latin"], variable: "--font-inter", display: "swap" });

export const metadata: Metadata = {
    title: "PlantToxiFind Admin",
    description: "Administrative dashboard for PlantToxiFind",
    icons: {
        icon: "/favicon.ico",
        apple: "/logo.png",
    },
};

export default function RootLayout({
    children,
}: Readonly<{
    children: React.ReactNode;
}>) {
    return (
        <html lang="en">
            <body className={`${inter.variable} font-sans bg-background-light text-text-light`}>
                <AuthProvider>
                    <AuthLayoutWrapper>
                        {children}
                    </AuthLayoutWrapper>
                    <ToastContainer />
                </AuthProvider>
            </body>
        </html>
    );
}
