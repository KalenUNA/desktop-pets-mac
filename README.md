# Desktop Pets for Mac (Limited Features) (No AI API)

A dog, cat, crow, and mouse wander across your Mac desktop. This native macOS edition uses the Windows project's pixel art, footstep poses, and sounds. A dog appears at first launch.

Food, toys, play between pets, and weather are currently available in the Windows edition.

**[Download for Mac](https://github.com/KalenUNA/desktop-pets-mac/raw/refs/heads/main/Desktop-Pets-macOS.zip)** · [Windows edition](https://github.com/KalenUNA/desktop-pets)

1. On a Mac running macOS 11 or later, unzip the download, move **Desktop Pets.app** to Applications, and open it. The same download contains Apple silicon and Intel executables.
2. Click the **crow head in the menu bar**. Click an animal name to show or hide it. The menu also controls dragging, sound, language, photos, and quitting.
3. Drag a pet to move it. Right-click or Control-click it to send it walking, put it to sleep, or ask for a note or photo.
4. Right-click a note or photo to close it. Drag it to move it. Double-click to hand it to an available pet.
5. Choose a local photo folder from the menu. **Open photos and notes** opens your editable files in Finder. Write one note per line in the appropriate language file.
6. Cursor grabbing is off by default. Turn it on in the menu to try it. Shake the mouse or press Esc to release.
7. Right-click a pet for its special activity. Pets also do these occasionally on their own.
   - **Dog** picks up a bone, digs with its front paws, and buries it. Ask it again to dig up the bone and lie down to chew.
   - **Crow** gathers icon copies for a nest and rests there after four deliveries. Drag the nest to move it.
   - **Cat** curls up behind an icon, then walks out when it wakes.
   - **Mouse** digs near the edge, dives headfirst into its burrow, and comes back out.
8. In the menu bar, **Animal activities** has separate permission and progress switches for each pet. Activities are allowed by default. Turn on retention to remember a nest, bone, sleeping spot, or burrow after quitting. **Use Finder desktop icons** lets the crow and cat visit actual icons. With this off, they use local app icons as props. Finder may request permission. The original files stay in place.

The Mac app has an ad-hoc signature and has not been notarized by Apple. macOS may ask you to approve opening it. To build it yourself with Xcode Command Line Tools, run `sh Build.sh`.

## Desktop Pets Mac 版（不完全功能）（无AI接口）

小狗、小猫、乌鸦和老鼠会在 Mac 桌面上走动。首次启动只出现小狗，四只动物沿用 Windows 版的像素造型、步态和音效。

食物、玩具、宠物之间的打闹和天气目前仅在 Windows 版提供。

**[下载 Mac 版](https://github.com/KalenUNA/desktop-pets-mac/raw/refs/heads/main/Desktop-Pets-macOS.zip)** · [Windows 版](https://github.com/KalenUNA/desktop-pets)

1. 系统要求为 macOS 11 或更高。解压后，把 **Desktop Pets.app** 拖进「应用程序」再打开。Intel 和 Apple 芯片使用同一个下载包。
2. 点击屏幕顶部菜单栏的**乌鸦头像**，再点动物名字让它出现或收起。拖动开关、声音、语言和退出也在这里。
3. 按住宠物就能拖动。右键或按住 Control 点宠物，可以让它散步、睡觉、叼便签或叼图片。
4. 右键便签或图片即可关闭。按住拖动可以换位置，双击可交给有空的宠物。
5. 在菜单里选自己的图片文件夹。「打开图片与便签目录」会在 Finder 中打开可编辑的文件，每条便签写一行。
6. 叼鼠标默认关闭，可以在菜单里开启。快速甩鼠标或按 Esc 即可挣脱。
7. 右键宠物即可点它的专属动作。散步时，它们也会偶尔自己做。
   - **小狗**叼起骨头，用前爪刨坑埋好。下次点「挖回骨头」，它会回到原处，挖出来趴着啃。
   - **乌鸦**叼图标的缩小副本回窝，收集四次后进去休息。按住窝可以拖动。
   - **小猫**缩在图标后睡觉，醒来会自己走出来。
   - **老鼠**在屏幕边角打洞，头先钻进去，过一会儿再探出来。
8. 菜单栏的「动物专属活动」可以分别设置每只宠物是否允许活动、退出后是否保留进度。默认允许活动，退出后清空进度。开启「使用 Finder 桌面图标」可让猫和乌鸦寻找真实桌面图标，首次可能需要授权。关闭时会用本机应用图标作为道具，原文件始终留在原处。

此版本使用本地签名，尚未经过 Apple 公证。首次启动可能需要你在系统设置中确认。已安装 Xcode 命令行工具的用户也可以用 `sh Build.sh` 本机编译。
