import "dotenv/config";

import { defineConfig, env } from "prisma/config";

export default defineConfig({
  schema: "prisma/schema.prisma",
  migrations: {
    path: "prisma/migrations",
  },
  // The CLI and migrations use the direct/session connection. The application
  // runtime will construct PrismaClient with the pooled DATABASE_URL adapter.
  datasource: {
    url: env("DIRECT_URL"),
  },
});
