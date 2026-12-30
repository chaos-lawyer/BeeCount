// Offline generation from the same ISC-licensed Lucide source used by the HTML.
const fs=require('fs'),path=require('path');
const root=path.resolve(__dirname,'../..'),icons=require(path.join(root,'tool/vendor/lucide/lucide.min.js')).icons;
const source=fs.readFileSync(path.join(root,'lib/services/data/category_service.dart'),'utf8').split('static IconData getCategoryIcon(')[1];
const names=[...source.matchAll(/case '([^']+)':/g)].map(m=>m[1]);
const aliases={
 category:'Shapes',label:'Tag',favorite:'Heart',local_dining:'UtensilsCrossed',restaurant:'Utensils',fastfood:'Hamburger',local_cafe:'Coffee',local_bar:'Beer',local_pizza:'Pizza',cake:'CakeSlice',breakfast_dining:'EggFried',lunch_dining:'HandPlatter',dinner_dining:'ChefHat',icecream:'IceCreamBowl',bakery_dining:'Croissant',liquor:'BottleWine',wine_bar:'Wine',restaurant_menu:'UtensilsCrossed',set_meal:'Fish',ramen_dining:'Soup',delivery_dining:'Bike',
 directions_car:'Car',directions_bus:'Bus',directions_subway:'TrainFrontTunnel',local_taxi:'CarTaxiFront',flight:'Plane',train:'TrainFront',motorcycle:'Motorbike',directions_bike:'Bike',directions_walk:'Footprints',boat:'Ship',electric_scooter:'Scooter',local_gas_station:'Fuel',local_parking:'SquareParking',local_shipping:'Truck',traffic:'TrafficCone',directions_railway:'TrainTrack',airport_shuttle:'BusFront',pedal_bike:'Bike',car_rental:'CarFront',
 shopping_cart:'ShoppingCart',local_mall:'Handbag',local_grocery_store:'ShoppingBasket',storefront:'Warehouse',local_offer:'Tag',receipt:'Receipt',sell:'Tag',price_check:'BadgeDollarSign',card_giftcard:'Gift',redeem:'Gift',inventory:'PackageOpen',add_shopping_cart:'ShoppingCart',loyalty:'BadgePercent',
 home:'House',family_restroom:'UsersRound',apartment:'Building2',cleaning_services:'BrushCleaning',plumbing:'Wrench',electrical_services:'PlugZap',flash_on:'Zap',water_drop:'Droplet',air:'Wind',kitchen:'Refrigerator',bathtub:'Bath',bed:'BedDouble',chair:'Armchair',table_restaurant:'Table',hvac:'AirVent',roofing:'House',foundation:'BrickWall',home_work:'Building2',home_repair_service:'ToolCase',
 phone_android:'Smartphone',phone_iphone:'Smartphone',tablet:'Tablet',computer:'Monitor',desktop_windows:'MonitorSpeaker',headset:'Headset',
 movie:'Clapperboard',music_note:'Music',sports_esports:'Gamepad2',theater_comedy:'Drama',casino:'Dices',celebration:'PartyPopper',party_mode:'Balloon',nightlife:'Martini',local_activity:'Ticket',attractions:'FerrisWheel',beach_access:'TreePalm',pool:'Waves',spa:'Flower2',games:'Gamepad',sports:'Trophy',sports_soccer:'Goal',sports_basketball:'CircleDot',sports_tennis:'CircleDot',group:'Users',
 local_hospital:'Hospital',medical_services:'HeartPulse',local_pharmacy:'Pill',health_and_safety:'ShieldPlus',medication:'Pill',fitness_center:'Dumbbell',self_improvement:'PersonStanding',psychology:'Brain',healing:'Bandage',monitor_heart:'ScanHeart',elderly:'UserRound',accessible:'Accessibility',medical_information:'ClipboardPlus',biotech:'Microscope',coronavirus:'Biohazard',vaccines:'Syringe',child_care:'Baby',
 school:'GraduationCap',book:'BookOpen',library_books:'LibraryBig',menu_book:'BookMarked',auto_stories:'BookOpenText',edit:'Pencil',create:'PencilLine',calculate:'Calculator',science:'FlaskConical',music_video:'FileMusic',translate:'Languages',language:'Globe',quiz:'CircleHelp',
 pets:'PawPrint',cruelty_free:'Rabbit',bug_report:'Bug',emoji_nature:'Flower',park:'TreeDeciduous',grass:'Sprout',forest:'Trees',agriculture:'Tractor',eco:'Leaf',local_florist:'Rose',yard:'LeafyGreen',
 checkroom:'Shirt',face:'Smile',face_retouching:'Sparkles',content_cut:'Scissors',dry_cleaning:'Shirt',local_laundry_service:'WashingMachine',iron:'Shirt',watch_later:'Timer',ring_volume:'PhoneCall',gesture:'HandGrab',
 work:'BriefcaseBusiness',work_outline:'BriefcaseBusiness',business:'Building',business_center:'Briefcase',engineering:'HardHat',design_services:'PencilRuler',construction:'Hammer',handyman:'Wrench',developer_mode:'CodeXml',gavel:'Gavel',balance:'Scale',support_agent:'Headset',
 account_balance:'Landmark',account_balance_wallet:'WalletCards',savings:'PiggyBank',show_chart:'ChartNoAxesCombined',analytics:'ChartColumn',paid:'BadgeDollarSign',money:'Banknote',currency_exchange:'Coins',payment:'HandCoins',receipt_long:'ReceiptText',request_quote:'FileText',monetization_on:'CircleDollarSign',price_change:'CirclePercent',euro:'Euro',yen:'JapaneseYen',
 emoji_events:'Trophy',volunteer_activism:'HandHeart',military_tech:'Medal',workspace_premium:'Award',verified:'BadgeCheck',auto_awesome:'Sparkles',new_releases:'BadgeAlert',toll:'Coins',confirmation_number:'Ticket',real_estate_agent:'MapPinHouse',energy_savings_leaf:'Leaf',solar_power:'Sun',oil_barrel:'Cylinder',electric_bolt:'Zap',
 schedule:'Clock',undo:'Undo2',refresh:'RefreshCw',autorenew:'RotateCw',update:'History',sync:'Repeat2',published_with_changes:'RefreshCcw',swap_horiz:'ArrowLeftRight',compare_arrows:'ArrowRightLeft',call_received:'ArrowDownLeft',input:'LogIn',move_down:'ArrowDownToLine',south:'ArrowDown',call_made:'ArrowUpRight',
 camera_alt:'Camera',photo_camera:'SwitchCamera',videocam:'Video',print:'Printer',local_post_office:'Mailbox',public:'Earth',place:'MapPinned',location_on:'MapPin',explore:'Compass',access_time:'AlarmClock',security:'ShieldCheck',subway:'TrainFront',directions_transit:'TrainFront',groups:'Users',network_cell:'Signal',devices_other:'MonitorSmartphone',card_travel:'BaggageClaim',hotel:'Hotel',child_friendly:'Baby',alt_route:'Route',build:'Drill',
 // Travel, transport, family, food, electronics and healthcare.
 cabin:'Tent',landscape:'Mountain',sailing:'Sailboat',kayaking:'Kayak',two_wheeler:'Motorbike',electric_car:'BatteryCharging',ev_station:'EvCharger',car_repair:'Toolbox',directions_run:'Activity',sports_volleyball:'Volleyball',
 crib:'BedSingle',stroller:'Baby',toys:'ToyBrick',local_fire_department:'Flame',local_drink:'GlassWater',rice_bowl:'Salad',kebab_dining:'Drumstick',outdoor_grill:'FlameKindling',bento:'Sandwich',local_library:'School',history_edu:'ScrollText',attach_file:'Paperclip',
 memory:'MemoryStick',scanner:'ScanLine',sim_card:'CardSim',desk:'LampDesk',recycling:'Recycle',vpn_key:'KeyRound',lock:'LockKeyhole',bloodtype:'Droplets',monitor_weight:'Weight',medication_liquid:'PillBottle',bedtime:'Moon',
 // Home improvement, expenses and seed categories.
 warning:'TriangleAlert',money_off:'BanknoteX',soup_kitchen:'CookingPot',carpenter:'Ruler',grid_view:'Grid2x2',outlet:'Plug',light:'LampCeiling',curtains:'Blinds',window:'DoorClosed',door_sliding:'DoorOpen',countertops:'LayoutPanelTop',format_paint:'PaintRoller',blinds:'PanelsTopLeft',devices:'MonitorSmartphone',subscriptions:'GalleryVerticalEnd',inventory_2:'Package',shower:'ShowerHead',
 accessibility:'PersonStanding',back_hand:'Hand',blender:'CookingPot',bubble_chart:'Grape',cloud:'CloudSync',chocolate:'Cookie',description:'FileSpreadsheet',face_retouching_natural:'WandSparkles',grain:'Wheat',hiking:'SportShoe',juice:'CupSoda',local_car_wash:'CarFront',model_training:'BrainCircuit',pet_supplies:'Bone',pie_chart:'ChartPie',play_circle:'CirclePlay',report_problem:'OctagonAlert',sports_cricket:'Banana',sports_martial_arts:'Swords',weekend:'Sofa',grade:'Star',help:'CircleHelp',smoking_rooms:'Cigarette',part_time:'Clock',
 // Additional identifiers already stored by previous versions or imports.
 food_bank:'Utensils',free_breakfast:'Coffee',house:'HouseHeart',theaters:'Clapperboard',more_horiz:'Ellipsis',payments:'Banknote',attach_money:'Banknote'
};
const mapped={};
for(const key of [...new Set([...names,...Object.keys(aliases)])]){
 const name=aliases[key]||key.split('_').map(x=>x[0].toUpperCase()+x.slice(1)).join('');
 if(!icons[name])throw Error('Missing Lucide alias: '+key+' -> '+name);
 mapped[key]=name;
}
const esc=s=>String(s).replaceAll('&','&amp;').replaceAll('"','&quot;');
for(const name of new Set([...Object.values(mapped),'Trash2','ImageOff','ArrowRight','ListFilter','Layers','GitMerge','Archive','FileCode2','Network','ListX','FolderMinus','CloudDownload','Images','Mic','Repeat2','Bell','Image','SunMoon','Moon','Maximize','Minimize','List','History','ArrowLeftRight'])){
 // Reuse shared UI assets without changing unrelated screens.
 const asset = path.join(root,'packages/beecount_ui/assets/icons',name+'.svg');
 if (fs.existsSync(asset)) continue;
 const children=icons[name].map(([tag,attrs])=>`<${tag} ${Object.entries(attrs).map(([k,v])=>`${k}="${esc(v)}"`).join(' ')}/>`).join('');
 const svg=`<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#262829" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${children}</svg>\n`;
 fs.writeFileSync(asset,svg);
}
const dart='// Generated by tool/v4/generate_category_line_icons.cjs.\n// Saved identifiers retain their meaning; custom image resolution stays separate.\nconst categoryLineIconNames = <String, String>{\n'+Object.entries(mapped).sort(([a],[b])=>a.localeCompare(b)).map(([k,v])=>`  '${k}': '${v}',`).join('\n')+'\n};\n';
fs.writeFileSync(path.join(root,'lib/pages/category/editor/bindings/category_line_icon_names.dart'),dart);
console.log(JSON.stringify({legacyIdentifiers:names.length,mappedIdentifiers:Object.keys(mapped).length,lineIcons:new Set(Object.values(mapped)).size}));
