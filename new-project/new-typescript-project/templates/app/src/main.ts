import { greet } from './index.js';

const app = document.querySelector<HTMLElement>('#app');
if (app) {
  app.textContent = greet('world');
}
