# 仙剑桌面宠物

一个原生 macOS 桌面宠物，使用 Swift、AppKit 和《仙剑奇侠传》像素素材实现，不依赖第三方库。

> 本项目为非官方爱好者项目。《仙剑奇侠传》人物、UI 和相关素材版权归其合法权利方所有。使用前请阅读 [免责声明与使用条款](DISCLAIMER.md)。

## 功能

- 支持顺序或随机自动切换形象，每 5 秒切换一次
- 可切换《仙剑奇侠传》三十一位角色：李逍遥、赵灵儿、林月如、阿奴、刘晋元、巫后、盖罗娇、天鬼皇、镇狱明王、拜月教主、酒剑仙、水魔兽、剑圣、李大娘、林天南、石长老、圣姑、白苗族长、巫王、彩依、韩医仙、韩梦慈、唐钰、阿桃、刘夫人、蛇妖男、姬三娘、柳媚娘、书中仙、沉思鬼、麒麟老人
- 原版像素人物与对话框 UI 素材
- 点击宠物打开菜单，打招呼时自动报出当前角色名字；打招呼期间切换形象会重新自我介绍
- 拖动宠物可以换位置并跨屏幕移动；菜单可切换迷你模式，窗口会缩到普通尺寸的 60%
- “保持清醒”调用 macOS 自带的 `caffeinate`
- “守卫模式”覆盖桌面，检测到鼠标或键盘操作时自动用摄像头拍照
- Touch ID 或系统密码验证后解除守卫，并保留紧急退出和系统锁屏出口
- 守卫界面显示本次进入守卫模式的具体时间
- 守卫照片保存到 `~/Desktop/仙剑桌面宠物/守卫照片`
- 菜单提供“测试摄像头”，失败时会显示具体原因并引导开启权限
- 退出或强制结束 app 时，防锁屏进程会自动清理

## 构建

```bash
./build.sh
```

## 运行

```bash
open ".build/仙剑桌面宠物.app"
```

## 预览图

```bash
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-li-xiaoyao-preview.png --skin liXiaoyao
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-zhao-linger-preview.png --skin zhaoLinger
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-lin-yueru-preview.png --skin linYueru
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-anu-preview.png --skin anu
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-liu-jinyuan-preview.png --skin liuJinyuan
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-wu-hou-preview.png --skin wuHou
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-gai-luojiao-preview.png --skin gaiLuojiao
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-tian-gui-huang-preview.png --skin tianGuiHuang
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-zhen-yu-ming-wang-preview.png --skin zhenYuMingWang
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-bai-yue-jiao-zhu-preview.png --skin baiYueJiaoZhu
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-jiu-jian-xian-preview.png --skin jiuJianXian
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-shui-mo-shou-preview.png --skin shuiMoShou
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-jian-sheng-preview.png --skin jianSheng
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-li-da-niang-preview.png --skin liDaNiang
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-lin-tian-nan-preview.png --skin linTianNan
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-shi-zhang-lao-preview.png --skin shiZhangLao
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-sheng-gu-preview.png --skin shengGu
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-bai-miao-zu-zhang-preview.png --skin baiMiaoZuZhang
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-wu-wang-preview.png --skin wuWang
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-cai-yi-preview.png --skin caiYi
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-han-yi-xian-preview.png --skin hanYiXian
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-han-meng-ci-preview.png --skin hanMengCi
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-tang-yu-preview.png --skin tangYu
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-a-tao-preview.png --skin aTao
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-liu-fu-ren-preview.png --skin liuFuRen
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-she-yao-nan-preview.png --skin sheYaoNan
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-ji-san-niang-preview.png --skin jiSanNiang
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-liu-mei-niang-preview.png --skin liuMeiNiang
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-shu-zhong-xian-preview.png --skin shuZhongXian
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-chen-si-gui-preview.png --skin chenSiGui
./.build/仙剑桌面宠物.app/Contents/MacOS/DesktopPet --render-preview pet-qi-lin-lao-ren-preview.png --skin qiLinLaoRen
```

## 素材版权

仙剑人物精灵提取自 `sdlpal` 兼容数据文件，人物美术版权归大宇资讯 / SoftStar 所有，不属于 SDLPAL 的 GPL 代码授权。仅限本机个人使用，不应随应用公开分发或商用。
