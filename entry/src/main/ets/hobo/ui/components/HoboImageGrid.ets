import { HoboPic } from '../../data/HoboModels';

@Component
export struct HoboImageGrid {
  pics: HoboPic[] = [];
  onOpen: (index: number) => void = () => {};

  private rows(): HoboPic[][] {
    const result: HoboPic[][] = [];
    if (this.pics.length === 2) {
      result.push(this.pics);
      return result;
    }
    const columns: number = 3;
    for (let index = 0; index < this.pics.length && index < 9; index += columns) {
      const row: HoboPic[] = [];
      for (let offset = 0; offset < columns; offset++) {
        const position: number = index + offset;
        if (position < this.pics.length && position < 9) {
          row.push(this.pics[position]);
        }
      }
      result.push(row);
    }
    return result;
  }

  private cellWidth(): string {
    if (this.pics.length === 1) {
      return '100%';
    }
    if (this.pics.length === 2) {
      return '49%';
    }
    return '32%';
  }

  @Builder
  singleImage() {
    Image(this.pics[0].large.length > 0 ? this.pics[0].large : this.pics[0].url)
      .width('100%')
      .height(170)
      .objectFit(ImageFit.Cover)
      .borderRadius(12)
      .backgroundColor($r('app.color.hobo_bg_secondary'))
      .onClick(() => {
        this.onOpen(0);
      })
  }

  build() {
    Column({ space: 4 }) {
      if (this.pics.length === 1) {
        this.singleImage()
      } else {
        ForEach(this.rows(), (row: HoboPic[], rowIndex: number) => {
          Row({ space: 4 }) {
            ForEach(row, (pic: HoboPic, colIndex: number) => {
              Image(pic.large.length > 0 ? pic.large : pic.url)
                .width(this.cellWidth())
                .aspectRatio(1)
                .objectFit(ImageFit.Cover)
                .borderRadius(8)
                .backgroundColor($r('app.color.hobo_bg_secondary'))
                .onClick(() => {
                  this.onOpen(this.pics.indexOf(pic));
                })
            }, (pic: HoboPic, colIndex: number): string => pic.pid + colIndex.toString())
          }
          .width('100%')
        }, (row: HoboPic[], rowIndex: number): string => rowIndex.toString())
      }
    }
    .width('100%')
    .margin({ top: 8 })
  }
}
