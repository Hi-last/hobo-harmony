import { HoboLoginView } from './HoboLoginView';

@Component
export struct HoboLoginPage {
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      HoboLoginView({
        pathStack: this.pathStack,
        onLoginSuccess: () => {
          this.pathStack.pop();
        }
      })
    }
    .title($r('app.string.hobo_login_title'))
    .backgroundColor($r('app.color.hobo_bg'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
    })
  }
}

@Builder
export function HoboLoginBuilder(): void {
  HoboLoginPage()
}
