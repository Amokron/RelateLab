import { appTasks } from '@ohos/hvigor-ohos-plugin';

// Materialize and verify both offline openings before resource collection.
require('./assets2d/prepare-films.cjs').prepareFilms();

export default {
  system: appTasks, /* Built-in plugin of Hvigor. It cannot be modified. */
  plugins: []       /* Custom plugin to extend the functionality of Hvigor. */
}