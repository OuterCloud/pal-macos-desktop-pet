# 小橘桌面宠物

一个原生 macOS 桌面宠物，使用 AppKit 和手绘像素块实现，不依赖第三方库。

## 功能

- 8-bit 像素风，可切换小象、小橘、三眼小侦探三种原创形象
- 新增《仙剑奇侠传》李逍遥、赵灵儿、林月如、阿奴四种人物形象
- 三眼形象为原创像素致敬设计，采用光头、红色第三只眼、白 T 恤、蓝披风、蓝裤、白鞋和红色兵器等辨识元素
- 点击宠物打开菜单
- 拖动宠物可以换位置
- “保持清醒”调用 macOS 自带的 `caffeinate`
- 退出或强制结束 app 时，防锁屏进程会自动清理

## 构建

```bash
./build.sh
```

## 运行

```bash
open DesktopPet.app
```

## 预览图

```bash
./DesktopPet.app/Contents/MacOS/DesktopPet --render-preview pet-elephant-preview.png --skin elephant
./DesktopPet.app/Contents/MacOS/DesktopPet --render-preview pet-cat-preview.png --skin cat
./DesktopPet.app/Contents/MacOS/DesktopPet --render-preview pet-threeeye-preview.png --skin threeEye
./DesktopPet.app/Contents/MacOS/DesktopPet --render-preview pet-li-xiaoyao-preview.png --skin liXiaoyao
./DesktopPet.app/Contents/MacOS/DesktopPet --render-preview pet-zhao-linger-preview.png --skin zhaoLinger
./DesktopPet.app/Contents/MacOS/DesktopPet --render-preview pet-lin-yueru-preview.png --skin linYueru
./DesktopPet.app/Contents/MacOS/DesktopPet --render-preview pet-anu-preview.png --skin anu
```

## 素材版权

仙剑人物精灵提取自 `sdlpal` 兼容数据文件，人物美术版权归大宇资讯 / SoftStar 所有，不属于 SDLPAL 的 GPL 代码授权。仅限本机个人使用，不应随应用公开分发或商用。
