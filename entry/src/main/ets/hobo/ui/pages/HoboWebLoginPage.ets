import { webview } from '@kit.ArkWeb';
import { BusinessError } from '@kit.BasicServicesKit';
import { HoboApiError } from '../../api/HoboHttpClient';
import { HoboCookieJar } from '../../api/HoboCookieJar';
import { HoboAccount } from '../../data/HoboModels';
import { HoboRepo } from '../../data/HoboRepo';
import { HoboConstants } from '../../utils/HoboConstants';

@Component
export struct HoboWebLoginPage {
  @State busy: boolean = false;
  @State errorText: string = '';
  @State loading: boolean = true;
  @State slow: boolean = false;
  @StorageProp('hoboSafeTop') safeTop: number = 0;
  private pathStack: NavPathStack = new NavPathStack();
  private controller: webview.WebviewController = new webview.WebviewController();
  private slowTimer: number = -1;
  private autoAttempted: boolean = false;

  aboutToAppear(): void {
    try {
      webview.WebCookieManager.clearAllCookiesSync();
    } catch (error) {
      this.autoAttempted = false;
    }
    this.startSlowTimer();
  }

  aboutToDisappear(): void {
    if (this.slowTimer >= 0) {
      clearTimeout(this.slowTimer);
      this.slowTimer = -1;
    }
  }

  private startSlowTimer(): void {
    if (this.slowTimer >= 0) {
      clearTimeout(this.slowTimer);
    }
    this.loading = true;
    this.slow = false;
    this.slowTimer = setTimeout(() => {
      this.loading = false;
      this.slow = true;
      this.slowTimer = -1;
    }, 20000);
  }

  private markLoaded(): void {
    this.loading = false;
    this.slow = false;
    if (this.slowTimer >= 0) {
      clearTimeout(this.slowTimer);
      this.slowTimer = -1;
    }
  }

  private reload(): void {
    this.startSlowTimer();
    try {
      this.controller.refresh();
    } catch (error) {
      this.errorText = '登录页刷新失败，请返回重试';
    }
  }

  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (error) {
      return;
    }
  }

  private readCookieHeader(url: string): string {
    try {
      return webview.WebCookieManager.fetchCookieSync(url, false);
    } catch (error) {
      return '';
    }
  }

  private collectCookies(urls: string[]): string[] {
    const merged: Record<string, string> = {};
    const order: string[] = [];
    for (let index = 0; index < urls.length; index++) {
      const header: string = this.readCookieHeader(urls[index]);
      if (header.length === 0) {
        continue;
      }
      const lines: string[] = HoboCookieJar.parseHeader(header);
      for (let lineIndex = 0; lineIndex < lines.length; lineIndex++) {
        const line: string = lines[lineIndex];
        const equals: number = line.indexOf('=');
        if (equals <= 0) {
          continue;
        }
        const name: string = line.substring(0, equals).trim();
        if (merged[name] === undefined) {
          order.push(name);
        }
        merged[name] = line;
      }
    }
    const result: string[] = [];
    for (let index = 0; index < order.length; index++) {
      result.push(merged[order[index]]);
    }
    return result;
  }

  private async finish(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.errorText = '';
    try {
      const mobileLines: string[] = this.collectCookies([
        'https://m.weibo.cn/',
        'https://passport.weibo.cn/'
      ]);
      const desktopLines: string[] = this.collectCookies([
        'https://weibo.com/',
        'https://s.weibo.com/'
      ]);
      const table: Record<string, string> = {};
      if (mobileLines.length > 0) {
        table[HoboConstants.DOMAIN_WEIBO_CN] = mobileLines.join('\n');
      }
      if (desktopLines.length > 0) {
        table[HoboConstants.DOMAIN_WEIBO_COM] = desktopLines.join('\n');
      }
      const auth: string = HoboCookieJar.authHeaderFor(table, 'm.weibo.cn');
      if (auth.indexOf('SUB=') < 0) {
        this.errorText = '还没有拿到登录 Cookie，请先在网页里完成登录';
        this.autoAttempted = false;
        return;
      }
      const account: HoboAccount | null = await HoboRepo.loginWithCookie(auth, table);
      if (account === null) {
        this.errorText = '登录状态无效，请重试';
        this.autoAttempted = false;
        return;
      }
      AppStorage.setOrCreate('hoboUid', account.uid);
      AppStorage.setOrCreate('hoboName', account.name);
      AppStorage.setOrCreate('hoboAvatar', account.avatar);
      AppStorage.setOrCreate('hoboGuest', false);
      AppStorage.setOrCreate('hoboLoggedIn', true);
      this.toast('登录成功：' + (account.name.length > 0 ? account.name : account.uid));
      this.pathStack.pop();
    } catch (error) {
      this.autoAttempted = false;
      if (error instanceof HoboApiError) {
        this.errorText = error.message;
      } else {
        const err: BusinessError = error as BusinessError;
        this.errorText = err.message ?? '登录失败';
      }
    } finally {
      this.busy = false;
    }
  }

  private tryAutoFinish(): void {
    if (this.busy || this.autoAttempted) {
      return;
    }
    let current: string = '';
    try {
      current = this.controller.getUrl();
    } catch (error) {
      current = '';
    }
    if (current.length === 0) {
      return;
    }
    const lower: string = current.toLowerCase();
    if (lower.indexOf('passport.weibo.cn') >= 0 || lower.indexOf('signin') >= 0) {
      return;
    }
    const onWeibo: boolean = lower.indexOf('m.weibo.cn') >= 0 ||
      lower.indexOf('weibo.com') >= 0;
    if (!onWeibo) {
      return;
    }
    const cookie: string = this.readCookieHeader('https://m.weibo.cn/');
    if (cookie.indexOf('SUB=') < 0) {
      return;
    }
    this.autoAttempted = true;
    this.finish();
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹ 返回')
            .fontSize(14)
            .fontColor($r('app.color.hobo_text'))
            .height(44)
            .padding({ left: 12, right: 12 })
            .onClick(() => {
              this.pathStack.pop();
            })
          Blank()
          Text('网页登录')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.hobo_text'))
          Blank()
          Text(this.busy ? '检查中…' : '完成')
            .fontSize(14)
            .fontColor(this.busy ? $r('app.color.hobo_text_tertiary') : $r('app.color.hobo_accent'))
            .height(44)
            .padding({ left: 12, right: 12 })
            .onClick(() => {
              this.finish();
            })
        }
        .width('100%')
        .height(52 + this.safeTop)
        .padding({ top: this.safeTop })
        .alignItems(VerticalAlign.Center)
        .backgroundColor($r('app.color.hobo_surface'))

        if (this.errorText.length > 0) {
          Text(this.errorText)
            .fontSize(12)
            .fontColor($r('app.color.hobo_danger'))
            .width('100%')
            .padding({ left: 14, right: 14, top: 6, bottom: 6 })
            .backgroundColor($r('app.color.hobo_surface'))
        }

        if (this.slow) {
          Row({ space: 10 }) {
            Text('登录页加载较慢，可点刷新重试')
              .fontSize(12)
              .fontColor($r('app.color.hobo_text_secondary'))
            Blank()
            Button('刷新')
              .height(30)
              .fontSize(12)
              .borderRadius(15)
              .backgroundColor($r('app.color.hobo_accent'))
              .onClick(() => this.reload())
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 4, bottom: 4 })
          .backgroundColor($r('app.color.hobo_surface'))
        }

        Stack({ alignContent: Alignment.Center }) {
          Web({ src: 'https://passport.weibo.cn/signin/login?entry=mweibo', controller: this.controller })
            .width('100%')
            .height('100%')
            .backgroundColor(Color.White)
            .onProgressChange((event: OnProgressChangeEvent) => {
              if (event.newProgress >= 90) {
                this.markLoaded();
                this.tryAutoFinish();
              }
            })
            .onPageEnd(() => {
              this.markLoaded();
              this.tryAutoFinish();
            })
          if (this.loading) {
            Column({ space: 10 }) {
              LoadingProgress()
                .width(28)
                .height(28)
                .color($r('app.color.hobo_accent'))
              Text('正在打开微博登录页…')
                .fontSize(13)
                .fontColor($r('app.color.hobo_text_secondary'))
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .backgroundColor($r('app.color.hobo_bg'))
          }
        }
        .width('100%')
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}

@Builder
export function HoboWebLoginBuilder(): void {
  HoboWebLoginPage()
}
