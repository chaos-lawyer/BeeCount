# Account artwork

## General icons

The 13 everyday presets use [Lucide](https://lucide.dev/icons/) v1.17.0 with a 2.2-unit stroke and tinted backgrounds. See the [Lucide and Feather notices](../../tool/vendor/lucide/LUCIDE-LICENSE). App and Web bundle identical 200 × 200 WebP tiles. The cash account type uses the same banknote in SVG. Choosing cash manually also works for groups and ledgers.

| Icon keys | Account names |
| --- | --- |
| `cash`, `medical`, `laundry` | 现金、医疗卡、洗衣卡 |
| `vip`, `meal`, `haircut`, `transit`, `topup` | VIP卡、饭卡、理发、公交卡、充值卡 |
| `gift`, `shopping`, `fuel`, `fitness`, `parking` | 礼品卡、购物卡、加油卡、健身卡、停车卡 |

Cash is available as a manual override. Medical and laundry aliases include 医保卡、就诊卡、干洗卡 and 洗衣店会员卡. Automatic matching uses the longest matching name or alias in the general catalog after existing bank, merchant and payment matches. Cash accounts only use the general catalog. Vehicles and real estate keep their type icons. These icons are separate from the list of banks.

### Refreshing the artwork

With Node and `sharp` 0.35.6 available to Node, run the following from the App repository. The optional directory points to the Web checkout. Regenerating both bundles requires no network. When refreshing already published Web images, also update the cache suffix used by the Web client.

```sh
node tool/render_account_icons.cjs ../BeeCount-Cloud/frontend/apps/web/public/icons/account
```

## Brand artwork

These bundled icons are supplied by the named developers in their App Store listings. The artwork identifies the institution or service associated with an account. Product entries such as Huabei or Yu’E Bao use the provider’s app icon.

| Asset | Publisher listing |
| --- | --- |
| `icbc.webp` | [中国工商银行](https://apps.apple.com/cn/app/id423514795) |
| `abc.webp` | [中国农业银行](https://apps.apple.com/cn/app/id515651240) |
| `boc.webp` | [中国银行](https://apps.apple.com/cn/app/id399608199) |
| `ccb.webp` | [中国建设银行](https://apps.apple.com/cn/app/id391965015) |
| `bocom.webp` | [交通银行](https://apps.apple.com/cn/app/id337876534) |
| `psbc.webp` | [中国邮政储蓄银行](https://apps.apple.com/cn/app/id493489515) |
| `cmb.webp` | [招商银行](https://apps.apple.com/cn/app/id392899425) |
| `ceb.webp` | [中国光大银行](https://apps.apple.com/cn/app/id447733826) |
| `cncb.webp` | [中信银行](https://apps.apple.com/cn/app/id422844108) |
| `spdb.webp` | [浦发银行](https://apps.apple.com/cn/app/id471855847) |
| `cib.webp` | [兴业银行](https://apps.apple.com/cn/app/id433592972) |
| `cmbc.webp` | [中国民生银行](https://apps.apple.com/cn/app/id523091708) |
| `pab.webp` | [平安银行](https://apps.apple.com/cn/app/id1085016815) |
| `cgb.webp` | [广发银行](https://apps.apple.com/cn/app/id415872960) |
| `hxb.webp` | [华夏银行](https://apps.apple.com/cn/app/id1473728816) |
| `bob.webp` | [北京银行](https://apps.apple.com/cn/app/id434831001) |
| `bos.webp` | [上海银行](https://apps.apple.com/cn/app/id631875777) |
| `mybank.webp` | [网商银行](https://apps.apple.com/cn/app/id1012867463) |
| `alipay.webp` | [支付宝](https://apps.apple.com/cn/app/id333206289) |
| `wechat.webp` | [微信](https://apps.apple.com/cn/app/id414478124) |
| `meituan.webp` | [美团](https://apps.apple.com/cn/app/id423084029) |
| `jd.webp` | [京东](https://apps.apple.com/cn/app/id414245413) |
| `jdfinance.webp` | [京东金融](https://apps.apple.com/cn/app/id895682747) |
| `licaitong.webp` | [腾讯理财通](https://apps.apple.com/cn/app/id1187801604) |
| `starbucks.webp` | [星巴克](https://apps.apple.com/cn/app/id499819758) |
| `luckin.webp` | [瑞幸咖啡](https://apps.apple.com/cn/app/id1296749505) |
| `sams.webp` | [山姆会员商店](https://apps.apple.com/cn/app/id818237113) |
| `freshippo.webp` | [盒马](https://apps.apple.com/cn/app/id1063183999) |
