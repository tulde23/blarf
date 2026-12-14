// blarf.admonis.app: the app's home page, privacy policy and support page. Static files only.
import { defineConfig } from 'astro/config';

export default defineConfig({
  site: 'https://blarf.admonis.app',
  trailingSlash: 'ignore',
  // CSS always goes in files, never inline, so the Content Security Policy in public/_headers
  // can allow styles from this site only.
  build: { inlineStylesheets: 'never' },
});
