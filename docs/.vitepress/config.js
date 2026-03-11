export default {
  title: 'Venizia Infra',
  description: 'Private Docker Registry with HTTPS, S3 storage, monitoring, and CI/CD integration.',
  lastUpdated: true,

  head: [
    ['meta', { name: 'theme-color', content: '#646cff' }],
    ['meta', { property: 'og:type', content: 'website' }],
    ['meta', { property: 'og:title', content: 'Venizia Infra' }],
    ['meta', { property: 'og:description', content: 'Private Docker Registry — HTTPS, S3, monitoring, CI/CD.' }],
  ],

  themeConfig: {
    siteTitle: 'Venizia Infra',

    nav: [
      { text: 'Home', link: '/' },
      {
        text: 'Registry',
        items: [
          { text: 'Overview', link: '/registry/' },
          { text: 'Production Checklist', link: '/registry/production' },
          { text: 'CI/CD Integration', link: '/registry/ci-cd' },
          { text: 'Upgrade Guide', link: '/registry/upgrade' },
          { text: 'Troubleshooting', link: '/registry/troubleshooting' },
        ],
      },
      { text: 'Setup', link: '/setup/' },
      { text: 'Skills', link: '/skills/' },
    ],

    sidebar: {
      '/registry/': [
        {
          text: 'Getting Started',
          items: [
            { text: 'Overview', link: '/registry/' },
            { text: 'Production Checklist', link: '/registry/production' },
          ],
        },
        {
          text: 'Storage Management',
          items: [
            { text: 'Garbage Collection', link: '/registry/garbage-collection' },
            { text: 'Retention Rules', link: '/registry/retention-rules' },
          ],
        },
        {
          text: 'Integration',
          items: [
            { text: 'CI/CD Integration', link: '/registry/ci-cd' },
            { text: 'Custom UI', link: '/registry/custom-ui' },
          ],
        },
        {
          text: 'Operations',
          items: [
            { text: 'Upgrade Guide', link: '/registry/upgrade' },
            { text: 'Troubleshooting', link: '/registry/troubleshooting' },
          ],
        },
      ],
      '/setup/': [
        {
          text: 'Host Setup',
          items: [
            { text: 'Remote Host Setup', link: '/setup/' },
          ],
        },
      ],
      '/skills/': [
        {
          text: 'Claude Code Skills',
          items: [
            { text: 'Overview & Install', link: '/skills/' },
          ],
        },
        {
          text: 'Skills',
          items: [
            { text: '/setup-cicd', link: '/skills/#setup-cicd' },
          ],
        },
      ],
    },

    outline: {
      level: [2, 3],
      label: 'On this page',
    },

    search: {
      provider: 'local',
    },

    socialLinks: [],

    footer: {
      message: 'Released under the MIT License.',
      copyright: 'Copyright © 2026 Venizia',
    },

    lastUpdated: {
      text: 'Last updated',
      formatOptions: { dateStyle: 'medium' },
    },
  },
}
