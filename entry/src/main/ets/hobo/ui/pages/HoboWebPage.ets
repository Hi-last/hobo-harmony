import { webview } from '@kit.ArkWeb';
import { common, OpenLinkOptions } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboCookieJar } from '../../api/HoboCookieJar';
import { HoboSession } from '../../data/HoboSession';
import { HoboSessionData } from '../../data/HoboModels';
import { HoboConstants } from '../../utils/HoboConstants';
import { HoboWebRouteParam } from '../../model/HoboRouteParams';
import { HoboTopBar } from '../components/HoboCommon';

const DOMAIN: number = 0x0123;

@Component
export struct HoboWebPage {
  @State param: HoboWebRouteParam = new HoboWebRouteParam('');
  @State loading: boolean = true;
  @State failed: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();
  private controller: webview.WebviewController = new webview.WebviewController();
  private controllerReady: boolean = false;
  private loaded: boolean = false;

  private fullUrl(): string {
    let url: string = this.param.url.trim();
    if (url.startsWith('//')) {
      url = 'https:' + url;
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://' + url;
    }
    return url;
  }

  private hostOf(url: string): string {
    const scheme: number = url.indexOf('://');
    const rest: string = scheme >= 0 ? url.substring(scheme + 3) : url;
    const slash: number = rest.indexOf('/');
    const host: string = slash >= 0 ? rest.substring(0, slash) : rest;
    const colon: number = host.indexOf(':');
    return colon >= 0 ? host.substring(0, colon) : host;
  }

  private cookieHeader(url: string): string {
    const host: string = this.hostOf(url);
    const session: HoboSessionData | null = HoboSession.getCurrent();
    if (session !== null) {
      const header: string = HoboCookieJar.headerFor(session.cookies, host);
      if (header.length > 0) {
        return header;
      }
      if (session.cookie.length > 0) {
        return session.cookie;
      }
    }
    return HoboSession.getVisitor();
  }

  private injectCookies(): void {
    const url: string = this.fullUrl();
    const host: string = this.hostOf(url);
    const origin: string = 'https://' + host;
    const header: string = this.cookieHeader(url);
    if (header.length === 0) {
      return;
    }
    const pairs: string[] = header.split(';');
    for (let index = 0; index < pairs.length; index++) {
      const pair: string = pairs[index].trim();
      if (pair.length === 0 || pair.indexOf('=') <= 0) {
        continue;
      }
      try {
        webview.WebCookieManager.configCookieSync(origin, pair);
      } catch (error) {
        hilog.warn(DOMAIN, 'HoboWebPage', 'cookie inject failed');
      }
    }
  }

  private openExternal(url: string): void {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    const context: common.UIAbilityContext = hostContext as common.UIAbilityContext;
    const options: OpenLinkOptions = {
      appLinkingOnly: false
    };
    try {
      context.openLink(url, options)
        .catch((error: BusinessError) => {
          hilog.warn(DOMAIN, 'HoboWebPage', 'open link failed: %{public}s', error.message);
        });
    } catch (error) {
      hilog.warn(DOMAIN, 'HoboWebPage', 'open link threw');
    }
  }

  private loadTarget(): void {
    const url: string = this.fullUrl();
    try {
      this.controller.setCustomUserAgent(HoboConstants.MOBILE_UA);
    } catch (error) {
      hilog.warn(DOMAIN, 'HoboWebPage', 'set user agent failed');
    }
    this.injectCookies();
    try {
      this.controller.loadUrl(url);
      this.loaded = true;
    } catch (error) {
      hilog.warn(DOMAIN, 'HoboWebPage', 'load url failed');
      this.loading = false;
      this.failed = true;
    }
  }

  private tryLoad(): void {
    if (this.loaded || !this.controllerReady || this.param.url.trim().length === 0) {
      return;
    }
    this.loadTarget();
  }

  build() {
    NavDestination() {
      Column() {
        HoboTopBar({
          barTitle: this.param.title.length > 0 ? this.param.title : '网页',
          backAction: () => {
            this.pathStack.pop();
          }
        })

        Stack() {
          Web({ src: '', controller: this.controller })
            .width('100%')
            .height('100%')
            .backgroundColor($r('app.color.hobo_bg'))
            .onControllerAttached(() => {
              this.controllerReady = true;
              this.tryLoad();
            })
            .onLoadIntercept((event: OnLoadInterceptEvent) => {
              const requestUrl: string = event.data.getRequestUrl();
              if (!requestUrl.startsWith('http://') && !requestUrl.startsWith('https://')) {
                this.openExternal(requestUrl);
                return true;
              }
              return false;
            })
            .onPageBegin(() => {
              this.loading = true;
              this.failed = false;
            })
            .onPageEnd(() => {
              this.loading = false;
            })
            .onErrorReceive((event: OnErrorReceiveEvent) => {
              if (event.request.isMainFrame()) {
                this.failed = true;
                this.loading = false;
              }
            })
          if (this.loading) {
            Column() {
              LoadingProgress()
                .width(28)
                .height(28)
                .color($r('app.color.hobo_accent'))
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .hitTestBehavior(HitTestMode.None)
          } else if (this.failed) {
            Column({ space: 12 }) {
              Text('网页加载失败')
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.hobo_text'))
              Button('重新加载')
                .height(36)
                .fontSize(13)
                .borderRadius(18)
                .backgroundColor($r('app.color.hobo_accent'))
                .onClick(() => {
                  this.loaded = false;
                  this.failed = false;
                  this.loading = true;
                  this.tryLoad();
                })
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
      .backgroundColor($r('app.color.hobo_bg'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      if (context.pathInfo.param !== undefined) {
        this.param = context.pathInfo.param as HoboWebRouteParam;
        this.tryLoad();
      }
    })
  }
}

@Builder
export function HoboWebBuilder(): void {
  HoboWebPage()
}
