type Preview = { src: string; alt: string; width: number; height: number };

export type Project =
  | { title: string; description: string; tags: string[]; visual: 'jipay'; href?: string; sourceHref?: string }
  | { title: string; description: string; tags: string[]; visual: 'skills'; href?: string; sourceHref?: string }
  | { title: string; description: string; tags: string[]; visual: 'image'; preview: Preview; href?: string; sourceHref?: string };

export const site = {
  name: 'Solomon Raj A',
  handle: 'SAWLEMON',
  url: 'https://sawlemon.fyi',
  description: 'Personal portfolio of Solomon Raj A, a Principal Consultant in Cybersecurity at Presidio.',
  role: 'Principal Consultant, Cybersecurity at Presidio',
  linkedin: 'https://www.linkedin.com/in/solomonraja/',
  github: 'https://github.com/sawlemon'
} as const;

export const interestGroups = [
  {
    title: 'Security Engineering',
    accent: false,
    columns: false,
    topics: [
      ['Detection engineering', 'Detection rules, lookups, and tuning on NG-SIEM platforms.'],
      ['Security automation', 'SOAR workflows that turn alerts into automated response.'],
      ['Vibe hacking', 'Hunting CTF flags with LLMs in the loop. Early days.']
    ]
  },
  {
    title: 'Cloud & Infrastructure',
    accent: false,
    columns: false,
    topics: [
      ['Cloud security', 'Security across cloud platforms and services.'],
      ['Cloud and DevOps engineering', 'Cloud platforms and delivery practices.'],
      ['Kubernetes and infrastructure as code', 'Modern infrastructure operations.']
    ]
  },
  {
    title: 'AI Security',
    accent: true,
    columns: false,
    topics: [
      ['AI and LLM security', 'LLM jailbreaking, adversarial ML, and the OWASP LLM Top 10.']
    ]
  },
  {
    title: 'Tools & Community',
    accent: false,
    columns: true,
    topics: [
      ['Open-source tools', 'Useful tools and community-led software.'],
      ['Technical writing and community education', 'Sharing practical knowledge clearly.']
    ]
  }
] as const;

export const projects: Project[] = [
  {
    title: 'JiPay',
    description: 'Split bills with friends and settle up with any UPI app. One organiser creates a split, everyone adds what they spent, and the app works out the simplest payments — then each person pays from whichever UPI app they like.',
    tags: ['Bill splitting', 'UPI payments', 'Mobile-first'],
    visual: 'jipay',
    href: 'https://split.sawlemon.fyi'
  },
  {
    title: 'LLM Report Card',
    description: 'A Markdown-driven report card of first-hand observations on LLM models and harnesses — not benchmarks. One Markdown file is the source of truth, validated at build time. Pick a model, harness and effort for the task at hand, flip through model cards, compare two models head to head, and see what 30 days of real token usage cost.',
    tags: ['LLM evaluation', 'React', 'Vite', 'GitHub Pages'],
    visual: 'image',
    preview: {
      src: '/images/llm-report-card-preview.jpg',
      alt: 'LLM Report Card home view asking what we are building today, with task buttons and a slot-machine style picker that suggests a model, harness, effort level and role',
      width: 2880,
      height: 1620
    },
    href: 'https://sawlemon.fyi/llm-reportcard/',
    sourceHref: 'https://github.com/sawlemon/llm-reportcard'
  },
  {
    title: 'LLM Skills',
    description: 'A library of reusable agent skills and prompt-improvement tooling for Claude Code, Codex, ZCode, and Cherry Studio — with evidence-gated learning extraction and review-before-apply workflows.',
    tags: ['Prompt engineering', 'MCP', 'Node.js', 'Python'],
    visual: 'skills',
    sourceHref: 'https://github.com/sawlemon/llm-skills'
  }
];

export const experience = [
  ['Principal Consultant', 'September 2026 to present'],
  ['Senior Consultant', 'June 2025 to September 2026'],
  ['Senior Cloud Engineer', 'March 2024 to July 2025'],
  ['Cloud Engineer', 'July 2022 to April 2024'],
  ['Associate Cloud Engineer', 'June 2021 to July 2022'],
  ['Cloud Engineer Trainee', 'October 2020 to June 2021']
] as const;

export const education = [
  ['BITS Pilani', 'Master of Technology, Cloud Computing', '2023 to 2025'],
  ['KGiSL Institute of Technology', 'Bachelor of Engineering, Computer Science and Engineering', '2017 to 2021']
] as const;

export type Credential = {
  name: string;
  date?: string;
  issuer: 'CrowdStrike' | 'NVIDIA' | 'Google Cloud' | 'Kubernetes' | 'Microsoft' | 'HashiCorp' | 'AWS';
  latest?: boolean;
};

// Active certifications only, newest first. Issue months come from LinkedIn.
export const credentials: Credential[] = [
  { name: 'CrowdStrike Certified SIEM Engineer (CCSE)', date: 'June 2026', issuer: 'CrowdStrike', latest: true },
  { name: 'NVIDIA Certified Associate: AI Infrastructure', date: 'March 2026', issuer: 'NVIDIA' },
  { name: 'CrowdStrike Certified Falcon Administrator (CCFA)', date: 'December 2025', issuer: 'CrowdStrike' },
  { name: 'Google Professional Cloud Architect', date: 'October 2024', issuer: 'Google Cloud' },
  { name: 'Microsoft AZ-400', date: 'July 2021', issuer: 'Microsoft' },
  { name: 'Microsoft Azure Fundamentals', date: 'June 2021', issuer: 'Microsoft' }
];
