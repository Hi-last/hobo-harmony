import { http } from '@kit.NetworkKit';
import { fileIo } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { HoboImageViewerRouteParam } from '../../model/HoboRouteParams';

@Component
export struct HoboImageViewerPage {
  @State param: HoboImageViewerRouteParam = new HoboImageViewerRouteParam([], 0);
  @State currentIndex: number = 0;
  @State saving: boolean = false;
  @StorageProp('hoboSafeTop') safeTop: number = 0;
  private pathStack: NavPathStack = new NavPathStack();

  private async saveCurrent(): Promise<void> {
    if (this.saving || this.param.urls.length === 0) {
      return;
    }
    const url: string = this.param.urls[this.currentIndex];
    if (url.length === 0) {
      return;
    }
    this.saving = true;
    const request: http.HttpRequest = http.createHttp();
    try {
      const response: http.HttpResponse = await request.request(url, {
        method: http.RequestMethod.GET,
        header: { 'Referer': 'https://m.weibo.cn/' },
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 30000,
        readTimeout: 60000
      });
      if (response.responseCode !== 200) {
        this.toast('下载失败');
        return;
      }
      const data: ArrayBuffer = response.result as ArrayBuffer;
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext === undefined) {
        return;
      }
      const context: common.UIAbilityContext = hostContext as common.UIAbilityContext;
      const helper: photoAccessHelper.PhotoAccessHelper = photoAccessHelper.getPhotoAccessHelper(context);
      const uri: string = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, 'jpg');
      const file: fileIo.File = await fileIo.open(uri, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE);
      try {
        await fileIo.write(file.fd, data);
      } finally {
        await fileIo.close(file.fd);
      }
      this.toast('已保存至相册');
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      this.toast(err.message ?? '保存失败');
    } finally {
      request.destroy();
      this.saving = false;
    }
  }

  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (error) {
      return;
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.param.urls.length === 0) {
          Text('没有图片')
            .fontSize(14)
            .fontColor(Color.White)
            .width('100%')
            .height('100%')
            .textAlign(TextAlign.Center)
        } else {
          Swiper() {
            ForEach(this.param.urls, (url: string, index: number) => {
              Image(url)
                .width('100%')
                .height('100%')
                .objectFit(ImageFit.Contain)
            }, (url: string, index: number): string => index.toString())
          }
          .width('100%')
          .height('100%')
          .index(this.param.index)
          .indicator(true)
          .loop(false)
          .onChange((index: number) => {
            this.currentIndex = index;
          })
        }

        Row() {
          Text('‹')
            .fontSize(30)
            .fontColor(Color.White)
            .width(44)
            .height(44)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.pathStack.pop();
            })
          Text((this.currentIndex + 1).toString() + ' / ' + this.param.urls.length.toString())
            .fontSize(12)
            .fontColor(Color.White)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
          SaveButton({ icon: SaveIconStyle.FULL_FILLED, buttonType: ButtonType.Circle })
            .iconSize(22)
            .width(40)
            .height(40)
            .onClick(async (event: ClickEvent, result: SaveButtonOnClickResult) => {
              if (result === SaveButtonOnClickResult.SUCCESS) {
                await this.saveCurrent();
              } else {
                this.toast('保存授权失败');
              }
            })
        }
        .width('100%')
        .height(56 + this.safeTop)
        .padding({ left: 16, right: 16, top: this.safeTop })
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Black)
    }
    .hideTitleBar(true)
    .backgroundColor(Color.Black)
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      if (context.pathInfo.param !== undefined) {
        this.param = context.pathInfo.param as HoboImageViewerRouteParam;
        this.currentIndex = this.param.index;
      }
    })
  }
}

@Builder
export function HoboImageViewerBuilder(): void {
  HoboImageViewerPage()
}
