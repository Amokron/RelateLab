import { UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  onWindowStageCreate(stage: window.WindowStage): void {
    stage.getMainWindowSync().setWindowSystemBarProperties({
      statusBarColor: '#0D191E',
      statusBarContentColor: '#F4EADE',
      navigationBarColor: '#0D191E',
      navigationBarContentColor: '#F4EADE'
    }).catch((): void => {});
    stage.loadContent('pages/Index');
  }
}
