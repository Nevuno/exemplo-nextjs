import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // standalone gera .next/standalone/server.js, que o Dockerfile copia.
  output: "standalone",
};

export default nextConfig;
