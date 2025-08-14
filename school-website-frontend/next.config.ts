import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // Enable static exports
  output: 'export',
  
  // Disable all type checking
  typescript: {
    ignoreBuildErrors: true,
  },
  
  // Disable all linting
  eslint: {
    ignoreDuringBuilds: true,
  },
  
  // Disable React strict mode
  reactStrictMode: false,
  
  // Configure images for static export
  images: {
    unoptimized: true,
    domains: [],
  },
  
  // Disable source maps
  productionBrowserSourceMaps: false,

  // Disable static optimization
  staticPageGenerationTimeout: 1000,

};

export default nextConfig;
