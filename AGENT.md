# Agent Guide

## Commands
- **Dev**: `bun dev` or `npm run dev` (Next.js with turbopack)
- **Build**: `bun run build` or `npm run build`
- **Lint**: `bun run lint` or `npm run lint`
- **Type check**: `bunx tsc --noEmit` or `npx tsc --noEmit`

## Code Style
- **TypeScript**: Strict mode enabled, use proper types
- **Imports**: Use `@/` prefix for local imports (configured in tsconfig paths)
- **Components**: Functional components with proper TypeScript props interfaces
- **Styling**: Tailwind CSS with `cn()` utility from `@/lib/utils` for class merging
- **UI Components**: shadcn/ui pattern with variant props using `class-variance-authority`
- **State**: Use Zustand for state management, React Hook Form for forms with Zod validation
- **Database**: Supabase with proper type generation
- **Naming**: camelCase for variables/functions, PascalCase for components/types
- **Error Handling**: Use proper error boundaries and toast notifications with react-hot-toast
- **File Structure**: App router (`app/`), reusable components (`components/`), utilities (`lib/`)

## Architecture
- Next.js 15 with App Router
- React 19, TypeScript 5, Tailwind CSS 4
- Supabase for auth and database
- shadcn/ui components with Radix UI primitives
