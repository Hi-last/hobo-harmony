import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { HoboTheme } from '../hobo/utils/HoboTheme';

const DOMAIN: number = 0x0103;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'Hobo', 'Ability onCreate');
    AppStorage.setOrCreate('hoboLoggedIn', false);
    AppStorage.setOrCreate('hoboGuest', false);
    AppStorage.setOrCreate('hoboUid', '');
    AppStorage.setOrCreate('hoboName', '');
    AppStorage.setOrCreate('hoboAvatar', '');
    HoboTheme.attach(this.context.getApplicationContext());
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'Hobo', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, 'Hobo', 'Ability onWindowStageCreate');
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'Hobo', 'Failed to load content: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'Hobo', 'Succeeded in loading content');
    });
    windowStage.getMainWindow().then((mainWindow: window.Window) => {
      mainWindow.setWindowLayoutFullScreen(true).then(() => {
        hilog.info(DOMAIN, 'Hobo', 'full screen layout enabled');
      }).catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'Hobo', 'set full screen failed: %{public}s', error.message);
      });
      mainWindow.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: '#FF1A1A1A',
        navigationBarContentColor: '#FF1A1A1A'
      }).catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'Hobo', 'set system bar failed: %{public}s', error.message);
      });
    }).catch((error: BusinessError) => {
      hilog.warn(DOMAIN, 'Hobo', 'get main window failed: %{public}s', error.message);
    });
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'Hobo', 'Failed to set colorMode: %{public}s', JSON.stringify(err));
    }
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, 'Hobo', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'Hobo', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'Hobo', 'Ability onBackground');
  }
}
