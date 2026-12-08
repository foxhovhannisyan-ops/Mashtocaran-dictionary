# Մաշտոցարան
Հայերեն բառերի և բառակապակցությունների առցանց բառարան՝ 10–12-րդ դասարանների համար։ Frontend՝ HTML/CSS/JavaScript, backend՝ Supabase։

## Գործառույթներ
- Հանրային որոնում՝ բառի, արտահայտության և բացատրության մեջ
- Դասարանի ու տեսակի զտիչներ
- Supabase Auth մուտք միայն հրավիրված աշխատակիցների համար
- Ներմուծողի անհատական add/edit/delete թույլտվություններ
- Ադմինի վահանակ, աշխատակիցների հրավերներ, աղբարկղ և վիճակագրություն
- Փափուկ ջնջում, վերականգնում, վերջնական ջնջում
- CSV ներմուծում և արտահանում

## Supabase
Project ref: cjqbdqgtjlalcjwfzqfc։ Սխեման կիրառված է Supabase-ում։ config.js-ում առկա են միայն հանրային URL-ն ու publishable key-ը։ Երբեք frontend-ում մի՛ տեղադրեք service_role/secret բանալիներ կամ գաղտնաբառեր։

### Ադմինի առաջին հաշիվ
1. Supabase Dashboard → Authentication → Users → Add user / Invite user։ Ստեղծեք mashtocaran@gmail.com հասցեով հաշիվ և հաստատեք այն։
2. SQL Editor-ում գործարկեք՝

```sql
update public.profiles set role='admin',can_add=true,can_edit=true,can_delete=true where lower(email)=lower('mashtocaran@gmail.com');
```

Գաղտնաբառը սահմանեք միայն Supabase-ի անվտանգ կառավարման միջավայրում։ Մի՛ գրեք այն կոդում կամ GitHub-ում։

### Հրավերներ
Ադմինի վահանակն օգտագործում է admin-create-user Edge Function-ը։ Հրավերների առաքման համար Supabase Auth-ում կարգավորեք SMTP և Site URL / Redirect URLs։

## Գործարկում և հրապարակում
Բացեք index.html-ը Live Server-ով կամ տեղադրեք static hosting-ում (Netlify/Vercel)՝ միացնելով GitHub repository-ն։ GitHub Pages-ը հասանելի է, եթե repository/account-ի կարգավորումները դա թույլ են տալիս։ Հրապարակելուց հետո robots.txt և sitemap.xml-ում փոխեք օրինակային հասցեն ձեր դոմենով և ավելացրեք կայքը Google Search Console-ում։

## Նշումներ
Առաջին ադմինի հաշիվը պետք է ստեղծվի Supabase Dashboard-ում, ապա բարձրացվի admin դերով SQL-ի միջոցով։ Email invitation-ի առաքումը կախված է SMTP կարգավորումներից։ Տվյալների անվտանգությունը վերահսկվում է Supabase RLS քաղաքականություններով։