# Blarf: store listings

The App Store first, then [Google Play](#google-play). Limits are the stores'; counts were checked.

## Name (30)
Blarf

## Subtitle (30): 26
Silly face filters, no ads

## Promotional text (170): 166
No ads. No tracking. No accounts. Blarf never even goes online, so your face stays on your phone. 58 silly face filters, free for real. Open wide and blarf a rainbow!

## Keywords (100): 98
Comma-separated, no spaces after commas. Apple already searches the name and subtitle, so these don't repeat them.

```
face filters,funny,silly,selfie,camera effects,mask,dog ears,alien,rainbow,kids,no ads,photo booth
```

## Description (4000): 3642

Silly face filters with nothing sneaky attached. No ads. No tracking. No accounts. Nothing ever leaves your phone.

Most "free" face filter apps make their money from you: ads between every photo, a "premium" pack behind a weekly subscription, and trackers watching what you do. Blarf has none of that. It was made by a dad whose daughter wanted funny filters without any of the junk, and it is free for everyone, for good.

YOUR FACE STAYS ON YOUR PHONE
• Blarf never connects to the internet. Not for ads, not for analytics, not for anything.
• The camera is used only on your iPhone, to draw the filters on your face. Nothing is uploaded, stored on a server or "used to improve our services."
• No accounts, no sign-in, no email address, no phone number.
• No tracking, no analytics and no third-party code of any kind.
• Your photos and videos go only where you put them. Save them to Photos or Share them with the iPhone's own share sheet. Blarf can add to your library but can't look through it, and keeps no copy of its own.
• The microphone is on only while you record a video.
• That is why the App Store privacy label says "Data Not Collected." It's true.

FREE. REALLY.
No price. No in-app purchases. No "premium" filters. No subscription hiding behind a free trial. No ads, ever. Every filter is yours from the first tap.

OPEN YOUR MOUTH. BLARF A RAINBOW.
Swipe through 58 filters that follow your face in 3D, and most of them react when you make a face back:
• Blarf: open wide and a rainbow pours out
• Pukey and Poop Mouth: open wide and… well, you can guess
• Carrot: bunny teeth and a carrot that gets shorter with every chomp
• Dracula and Werewolf: fangs and bats, fur and an AWOOO!
• Pup: floppy ears and a nose, and a tongue when you open your mouth
• Googly: giant googly eyes that slosh around when you shake your head
• Bubblegum: pucker up to blow a bubble that grows and grows… then POPS
• Cool: pixel shades drop onto your eyes; raise your eyebrows to flip them up
• Big Nose, Big Eyes, Big Ears, Big Head, Big Mouth, Big Chin, Lips, Nostrils, Chipmunk, Chubby and Pinchy: funhouse-mirror faces, with a slider from teeny to enormous
• Squishy: your face is putty. Drag it on the screen to pull your nose out or stretch your cheeks
• Baldy, Afro, Mohawk, Pigtails, Bowl Cut and Long Locks: new hair, or none at all
• Unibrow and Beard: slide from scruffy to enormous
• Dragon: open your mouth and breathe fire
• Steamy: frown and your face goes red, with steam out of your ears
• Boo: open wide and a BOO! comes out
• Hero: open your mouth for POW! and ZAP!
• Wizard: open your mouth to cast a sparkly spell
• Astronaut: open wide and launch rockets from your space helmet
• Froggy: bug eyes, a buzzing fly, and a tongue that shoots out
• Unicorn, Royal and Angel: smile for sparkles
• Devil: frown and your horns catch fire
• Fishy: puff your cheeks to blow bubbles
• Love: smile and hearts float up
• Flower: smile and butterflies flutter out of your sunflower
• Sleepy: close your eyes for Zzz's
• Party: open wide for confetti
• Robot: blink and your antenna lights up

PILE THEM ON
Googly eyes AND a top hat? Yes. Tap Add to keep a filter on, then swipe to the next. As many as fit across your screen, up to eight at once.

MAKE A VIDEO
Tap the button for a photo, or hold it down for a video, sound and all.

GOT A PHOTO ALREADY?
Pick one from your library and silly it up: puppy ears, crowns, heart shades, big noses and big eyes, on every face in the picture, cats and dogs included. Blarf only sees the photo you pick.

AND MORE
Bunny, Kitty, Piggy, Alien, Heart shades, Clown, Fancy, Pirate, plus Snowy, Reindeer and Holiday for the winter.

SAFE TO HAND TO A KID
There is nothing to buy, nothing to sign up for, no ads to tap and no strangers to talk to. Just a camera, a lot of silly faces, and a lot of giggling.

Blarf needs an iPhone with Face ID (iPhone X or newer).

## URLs
- Support: https://blarf.app/support/
- Marketing: https://blarf.app/
- Privacy policy: https://blarf.app/privacy/

## Category
Primary: Photo & Video. Secondary: Entertainment. Not the Kids category.

## Age rating
Answer "None" to everything → 4+.

## App Privacy
Data collection: **No, we do not collect data from this app.**

## Copyright
2026 Admonis LLC

## App Review notes

Blarf is a free personal project: original face filters built with ARKit face tracking. It needs a
device with a TrueDepth camera (Face ID). There is no login, and the app makes no network
connections at all: no ads, analytics or third-party SDKs. The camera is used only on the device to
draw the filters. After the shutter, a preview offers Save (add-only Photos permission) and Share
(the system share sheet); nothing is saved or sent unless the user taps one. Holding the shutter records
a video; the microphone is used only then, for its sound.

To try it: open the app, allow the camera, and open your mouth with the "Blarf" or "Pup" filter
selected.

## Screenshots
`python store/render.py` writes one folder per App Store Connect slot. Each slot takes only its own
sizes, so drop each folder on its matching slot:
- `store/out/screenshots/iphone-6.9-inch/`: 1320×2868 (large display with Dynamic Island)
- `store/out/screenshots/iphone-6.3-inch/`: 1206×2622 (medium display with Dynamic Island)
- `store/out/screenshots/iphone-6.1-inch/`: 1179×2556 (medium display, older size)
- `store/out/screenshots/iphone-6.5-inch/`: 1284×2778

The screens are the real app, photographed on a simulator by `store/capture_ios.py` (on a Mac) and
`store/capture_android.py`, with a made-up person (`store/demo-face.jpg`) at the camera. A missing one
gets a loud PLACEHOLDER; don't upload those.

## Product page art
`python store/product_page.py` writes `store/out/product-page/`: header 3840×1646, search results
3840×2560, universal 5244×2950.

# Google Play

## App name (30)
Blarf

## Short description (80): 69
Silly face filters. No ads, no tracking, no accounts. Free, for real.

## Full description (4000): 3633

Silly face filters with nothing sneaky attached. No ads. No tracking. No accounts. Nothing ever leaves your phone.

Most "free" face filter apps make their money from you: ads between every photo, a "premium" pack behind a weekly subscription, and trackers watching what you do. Blarf has none of that. It was made by a dad whose daughter wanted funny filters without any of the junk, and it is free for everyone, for good.

YOUR FACE STAYS ON YOUR PHONE
• Blarf never connects to the internet. Not for ads, not for analytics, not for anything.
• The camera is used only on your phone, to draw the filters on your face. Nothing is uploaded, stored on a server or "used to improve our services."
• No accounts, no sign-in, no email address, no phone number.
• No tracking and no analytics. Blarf doesn't even have permission to use the internet.
• Your photos and videos go only where you put them. Save them to your gallery or Share them with your phone's own share menu. Blarf can't look through your photos, and keeps no copy of its own.
• The microphone is on only while you record a video.
• That is why the Data safety section says no data is collected or shared. It's true.

FREE. REALLY.
No price. No in-app purchases. No "premium" filters. No subscription hiding behind a free trial. No ads, ever. Every filter is yours from the first tap.

OPEN YOUR MOUTH. BLARF A RAINBOW.
Swipe through 58 filters that follow your face in 3D, and most of them react when you make a face back:
• Blarf: open wide and a rainbow pours out
• Pukey and Poop Mouth: open wide and… well, you can guess
• Carrot: bunny teeth and a carrot that gets shorter with every chomp
• Dracula and Werewolf: fangs and bats, fur and an AWOOO!
• Pup: floppy ears and a nose, and a tongue when you open your mouth
• Googly: giant googly eyes that slosh around when you shake your head
• Bubblegum: pucker up to blow a bubble that grows and grows… then POPS
• Cool: pixel shades drop onto your eyes; raise your eyebrows to flip them up
• Big Nose, Big Eyes, Big Ears, Big Head, Big Mouth, Big Chin, Lips, Nostrils, Chipmunk, Chubby and Pinchy: funhouse-mirror faces, with a slider from teeny to enormous
• Squishy: your face is putty. Drag it on the screen to pull your nose out or stretch your cheeks
• Baldy, Afro, Mohawk, Pigtails, Bowl Cut and Long Locks: new hair, or none at all
• Unibrow and Beard: slide from scruffy to enormous
• Dragon: open your mouth and breathe fire
• Steamy: frown and your face goes red, with steam out of your ears
• Boo: open wide and a BOO! comes out
• Hero: open your mouth for POW! and ZAP!
• Wizard: open your mouth to cast a sparkly spell
• Astronaut: open wide and launch rockets from your space helmet
• Froggy: bug eyes, a buzzing fly, and a tongue that shoots out
• Unicorn, Royal and Angel: smile for sparkles
• Devil: frown and your horns catch fire
• Fishy: puff your cheeks to blow bubbles
• Love: smile and hearts float up
• Flower: smile and butterflies flutter out of your sunflower
• Sleepy: close your eyes for Zzz's
• Party: open wide for confetti
• Robot: blink and your antenna lights up

PILE THEM ON
Googly eyes AND a top hat? Yes. Tap Add to keep a filter on, then swipe to the next. As many as fit across your screen, up to eight at once.

MAKE A VIDEO
Tap the button for a photo, or hold it down for a video, sound and all.

GOT A PHOTO ALREADY?
Pick one from your library and silly it up: puppy ears, crowns, heart shades, big noses and big eyes, on every face in the picture, cats and dogs included. Blarf only sees the photo you pick.

AND MORE
Bunny, Kitty, Piggy, Alien, Heart shades, Clown, Fancy, Pirate, plus Snowy, Reindeer and Holiday for the winter.

SAFE TO HAND TO A KID
There is nothing to buy, nothing to sign up for, no ads to tap and no strangers to talk to. Just a camera, a lot of silly faces, and a lot of giggling.

Blarf needs Android 10 or newer.

## Category
App, Photography. Contains ads: No. Free.

## Data safety
Does the app collect or share any user data? **No.** The app has no internet permission.

## Graphics
- `store/out/play/icon-512.png`: 512×512 (`python store/play.py`)
- `store/out/play/feature-1024x500.png`: 1024×500 (`python store/play.py`)
- `store/out/screenshots/android-phone/`: 1080×1920 (`python store/render.py`)

## First upload
Google takes an app's first bundle only by hand, in Play Console. `fluxon build blarf-android android
bundle` makes the signed one.
