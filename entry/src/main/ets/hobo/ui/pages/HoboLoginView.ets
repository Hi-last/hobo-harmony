import { BusinessError } from '@kit.BasicServicesKit';
import { HoboApiError } from '../../api/HoboHttpClient';
import { HoboAccount } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboEmptyRouteParam } from '../../model/HoboRouteParams';

@Component
export struct HoboLoginView {
  onLoginSuccess: () => void = () => {};
  pathStack: NavPathStack = new NavPathStack();
  @State cookieText: string = '';
  @State busy: boolean = false;
  @State errorText: string = '';

  private toast(message: ResourceStr): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (error) {
      return;
    }
  }

  private async loginByCookie(): Promise<void> {
    if (this.busy) {
      return;
    }
    const cookie: string = this.cookieText.trim();
    if (cookie.length === 0) {
      this.toast($r('app.string.hobo_login_cookie_invalid'));
      return;
    }
    this.busy = true;
    this.errorText = '';
    try {
      const account: HoboAccount | null = await HoboRepo.loginWithCookie(cookie);
      if (account === null) {
        this.errorText = 'Cookie 无效或已过期';
        this.toast($r('app.string.hobo_login_cookie_invalid'));
        return;
      }
      this.applyAccount(account);
    } catch (error) {
      this.handleError(error);
    } finally {
      this.busy = false;
    }
  }

  private applyAccount(account: HoboAccount): void {
    AppStorage.setOrCreate('hoboUid', account.uid);
    AppStorage.setOrCreate('hoboName', account.name);
    AppStorage.setOrCreate('hoboAvatar', account.avatar);
    AppStorage.setOrCreate('hoboGuest', false);
    AppStorage.setOrCreate('hoboLoggedIn', true);
    this.toast($r('app.string.hobo_login_success'));
    this.onLoginSuccess();
  }

  private handleError(error: Error): void {
    if (error instanceof HoboApiError) {
      this.errorText = error.message;
    } else {
      const err: BusinessError = error as BusinessError;
      this.errorText = err.message ?? '登录失败';
    }
  }

  private openWebLogin(): void {
    this.pathStack.pushDestinationByName('HoboWebLogin', new HoboEmptyRouteParam())
      .catch((error: BusinessError) => {
        this.toast(error.message);
      });
  }

  private async enterGuest(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    try {
      await HoboRepo.enterGuest();
      AppStorage.setOrCreate('hoboGuest', true);
      AppStorage.setOrCreate('hoboLoggedIn', true);
      this.onLoginSuccess();
    } finally {
      this.busy = false;
    }
  }

  build() {
    Scroll() {
      Column({ space: 18 }) {
        Column({ space: 10 }) {
          Text('H')
            .fontSize(30)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .width(72)
            .height(72)
            .textAlign(TextAlign.Center)
            .borderRadius(24)
            .backgroundColor($r('app.color.hobo_accent'))
          Text($r('app.string.hobo_login_title'))
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.hobo_text'))
          Text($r('app.string.hobo_login_subtitle'))
            .fontSize(13)
            .fontColor($r('app.color.hobo_text_secondary'))
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .margin({ top: 48, bottom: 8 })

        Button() {
          Text($r('app.string.hobo_login_web'))
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
        }
        .width('100%')
        .height(48)
        .borderRadius(14)
        .backgroundColor($r('app.color.hobo_accent'))
        .onClick(() => {
          this.openWebLogin();
        })

        Column({ space: 8 }) {
          Text('或粘贴浏览器 Cookie')
            .fontSize(13)
            .fontColor($r('app.color.hobo_text_secondary'))
            .width('100%')
          TextArea({ placeholder: $r('app.string.hobo_login_cookie_hint'), text: this.cookieText })
            .height(110)
            .fontSize(13)
            .borderRadius(12)
            .backgroundColor($r('app.color.hobo_surface'))
            .border({ width: 1, color: $r('app.color.hobo_border') })
            .onChange((value: string) => {
              this.cookieText = value;
            })
          Button() {
            if (this.busy) {
              LoadingProgress()
                .width(20)
                .height(20)
                .color(Color.White)
            } else {
              Text($r('app.string.hobo_login_paste'))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(Color.White)
            }
          }
          .width('100%')
          .height(44)
          .borderRadius(12)
          .backgroundColor($r('app.color.hobo_text'))
          .enabled(!this.busy)
          .onClick(() => {
            this.loginByCookie();
          })
        }
        .width('100%')

        if (this.errorText.length > 0) {
          Text(this.errorText)
            .fontSize(12)
            .fontColor($r('app.color.hobo_danger'))
            .width('100%')
            .maxLines(3)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }

        Row({ space: 8 }) {
          Divider()
            .layoutWeight(1)
            .color($r('app.color.hobo_border'))
          Text('游客')
            .fontSize(11)
            .fontColor($r('app.color.hobo_text_tertiary'))
          Divider()
            .layoutWeight(1)
            .color($r('app.color.hobo_border'))
        }
        .width('100%')
        .margin({ top: 6 })

        Button() {
          Text($r('app.string.hobo_login_guest'))
            .fontSize(14)
            .fontColor($r('app.color.hobo_text'))
        }
        .width('100%')
        .height(44)
        .borderRadius(12)
        .backgroundColor($r('app.color.hobo_surface'))
        .border({ width: 1, color: $r('app.color.hobo_border') })
        .enabled(!this.busy)
        .onClick(() => {
          this.enterGuest();
        })
      }
      .width('100%')
      .padding({ left: 24, right: 24, bottom: 40 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.hobo_bg'))
  }
}
