import { HoboSettings } from '../../data/HoboSettings';

class HoboCityOption {
  name: string = '';
  lat: string = '';
  lon: string = '';

  constructor(name: string, lat: string, lon: string) {
    this.name = name;
    this.lat = lat;
    this.lon = lon;
  }
}

@Component
export struct HoboNearbyCitiesPage {
  private pathStack: NavPathStack = new NavPathStack();
  private cities: HoboCityOption[] = [
    new HoboCityOption('上海', '31.2304', '121.4737'),
    new HoboCityOption('北京', '39.9042', '116.4074'),
    new HoboCityOption('广州', '23.1291', '113.2644'),
    new HoboCityOption('深圳', '22.5431', '114.0579'),
    new HoboCityOption('杭州', '30.2741', '120.1551'),
    new HoboCityOption('成都', '30.5728', '104.0668'),
    new HoboCityOption('武汉', '30.5928', '114.3055'),
    new HoboCityOption('西安', '34.3416', '108.9398'),
    new HoboCityOption('南京', '32.0603', '118.7969'),
    new HoboCityOption('重庆', '29.5630', '106.5516')
  ];

  private async select(city: HoboCityOption): Promise<void> {
    const settings: HoboSettings = HoboSettings.load();
    settings.nearbyName = city.name;
    settings.nearbyLat = city.lat;
    settings.nearbyLon = city.lon;
    await settings.save();
    AppStorage.setOrCreate('hoboNearbyVersion', Date.now());
    this.getUIContext().getPromptAction().showToast({ message: '已切换到' + city.name });
    this.pathStack.pop();
  }

  build() {
    NavDestination() {
      List({ space: 0 }) {
        ForEach(this.cities, (city: HoboCityOption) => {
          ListItem() {
            Row() {
              Text(city.name)
                .fontSize(14)
                .fontColor($r('app.color.hobo_text'))
              Blank()
              Text('›')
                .fontSize(18)
                .fontColor($r('app.color.hobo_text_tertiary'))
            }
            .width('100%')
            .height(50)
            .padding({ left: 18, right: 18 })
            .onClick(() => {
              this.select(city);
            })
          }
        }, (city: HoboCityOption): string => city.name)
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
    }
    .title('同城城市')
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}

@Builder
export function HoboNearbyCitiesBuilder(): void {
  HoboNearbyCitiesPage()
}
