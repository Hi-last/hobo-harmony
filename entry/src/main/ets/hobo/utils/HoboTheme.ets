import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboConstants } from './HoboConstants';

const DOMAIN: number = 0x0100;

export class HoboTheme {
  private static appContext: common.ApplicationContext | null = null;
  private static dark: boolean = false;

  static attach(context: common.ApplicationContext): void {
    HoboTheme.appContext = context;
  }

  static apply(mode: string, systemDark: boolean): void {
    let dark: boolean = false;
    let colorMode: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    if (mode === HoboConstants.THEME_DARK) {
      dark = true;
      colorMode = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    } else if (mode === HoboConstants.THEME_LIGHT) {
      dark = false;
      colorMode = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    } else {
      dark = systemDark;
      colorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    }
    HoboTheme.dark = dark;
    if (HoboTheme.appContext === null) {
      return;
    }
    try {
      HoboTheme.appContext.setColorMode(colorMode);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.error(DOMAIN, 'HoboTheme', 'setColorMode failed: %{public}s', err.message);
    }
  }

  static isDark(): boolean {
    return HoboTheme.dark;
  }
}
