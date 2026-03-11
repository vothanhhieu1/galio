export default {
  title: 'Venizia Infra',
  description: 'Infrastructure documentation: Docker Registry, remote host setup, and operations.',
  themeConfig: {
    nav: [
      { text: 'Home', link: '/' },
      { text: 'Registry', link: '/registry/' },
      { text: 'Setup', link: '/setup/' },
    ],
    sidebar: {
      '/registry/': [
        {
          text: 'Registry',
          items: [
            { text: 'Overview', link: '/registry/' },
            { text: 'Garbage Collection', link: '/registry/garbage-collection' },
            { text: 'Retention Rules', link: '/registry/retention-rules' },
            { text: 'Production Checklist', link: '/registry/production' },
            { text: 'CI/CD Integration', link: '/registry/ci-cd' },
            { text: 'Custom UI', link: '/registry/custom-ui' },
            { text: 'Upgrade Guide', link: '/registry/upgrade' },
            { text: 'Troubleshooting', link: '/registry/troubleshooting' },
          ],
        },
      ],
      '/setup/': [
        {
          text: 'Setup',
          items: [
            { text: 'Remote Host Setup', link: '/setup/' },
          ],
        },
      ],
    },
    socialLinks: [],
    footer: {
      message: 'Venizia Infrastructure',
      copyright: 'Copyright © 2026',
    },
  },
}
