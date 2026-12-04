package com.tiktokby;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.ScrollView;
import android.widget.SimpleAdapter;
import android.widget.TextView;
import android.widget.Toast;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

public class SettingsActivity extends Activity {

    static final String PREFS = "tiktokby";

    // country -> {name, MCC}
    static final String[][] REGIONS = {
        {"WW", "Все страны", "0"},
        {"US", "США", "310"},
        {"GB", "Великобритания", "234"},
        {"DE", "Германия", "262"},
        {"FR", "Франция", "208"},
        {"KZ", "Казахстан", "401"},
        {"RU", "Россия", "250"},
        {"UA", "Украина", "255"},
        {"UZ", "Узбекистан", "434"},
        {"JP", "Япония", "440"},
        {"KR", "Корея", "450"},
        {"ID", "Индонезия", "510"},
        {"BR", "Бразилия", "724"},
        {"MX", "Мексика", "334"},
        {"SA", "Саудовская Аравия", "420"},
        {"AE", "ОАЭ", "424"},
        {"TR", "Турция", "286"},
        {"TH", "Таиланд", "520"},
        {"VN", "Вьетнам", "452"},
        {"PH", "Филиппины", "515"},
        {"IN", "Индия", "404"},
        {"EG", "Египет", "602"},
    };

    static final String[][] SECTIONS = {
        {"region", "Регион", "смена региона ленты"},
        {"look", "Внешний вид", "темы, AMOLED"},
        {"feed", "Лента", "фильтры, автопрокрутка"},
        {"play", "Воспроизведение", "автоплей, громкость"},
        {"dl", "Загрузки", "скачивание без вотермарки"},
        {"more", "Еще", "прочее"},
    };

    LinearLayout root;
    SharedPreferences prefs;

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        prefs = getSharedPreferences(PREFS, MODE_PRIVATE);
        root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#0d0d0d"));
        root.setPadding(dp(20), dp(24), dp(20), dp(24));
        setContentView(root);
        showMain();
    }

    void showMain() {
        root.removeAllViews();
        TextView title = new TextView(this);
        title.setText("TikTokBY Настройки");
        title.setTextColor(Color.WHITE);
        title.setTextSize(26);
        title.setTypeface(null, Typeface.BOLD);
        title.setPadding(0, dp(10), 0, dp(18));
        root.addView(title);

        String cur = currentRegionName();
        for (String[] s : SECTIONS) {
            String sub = s[0].equals("region") ? cur : s[2];
            root.addView(sectionButton(s[1], sub, v -> onSection(s[0])));
        }

        TextView foot = new TextView(this);
        foot.setText("TikTokBY mod · для личного использования");
        foot.setTextColor(Color.parseColor("#666666"));
        foot.setTextSize(12);
        foot.setGravity(Gravity.CENTER);
        foot.setPadding(0, dp(24), 0, 0);
        root.addView(foot);
    }

    void onSection(String id) {
        if (id.equals("region")) showRegions();
        else toast("Раздел «" + id + "» в работе");
    }

    void showRegions() {
        root.removeAllViews();
        TextView title = new TextView(this);
        title.setText("Регион ленты");
        title.setTextColor(Color.WHITE);
        title.setTextSize(22);
        title.setTypeface(null, Typeface.BOLD);
        title.setPadding(0, dp(10), 0, dp(6));
        root.addView(title);

        TextView hint = new TextView(this);
        hint.setText("Выбранная страна подменяется в данных устройства (SIM/локаль). Применение — перезапусти тикток после смены.");
        hint.setTextColor(Color.parseColor("#888888"));
        hint.setTextSize(12);
        hint.setPadding(0, 0, 0, dp(14));
        root.addView(hint);

        List<Map<String, String>> data = new ArrayList<>();
        final String curCode = prefs.getString("region_code", "WW");
        for (String[] r : REGIONS) {
            Map<String, String> m = new HashMap<>();
            m.put("name", (r[0].equals(curCode) ? "● " : "") + r[1]);
            data.add(m);
        }
        SimpleAdapter ad = new SimpleAdapter(this, data,
                android.R.layout.simple_list_item_1,
                new String[]{"name"}, new int[]{android.R.id.text1});
        ListView lv = new ListView(this);
        lv.setAdapter(ad);
        lv.setDivider(null);
        lv.setBackgroundColor(Color.parseColor("#161616"));
        root.addView(lv, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        lv.setOnItemClickListener((p, v, pos, id) -> {
            String[] r = REGIONS[pos];
            prefs.edit().putString("region_code", r[0]).putString("region_mcc", r[2]).apply();
            toast("Регион: " + r[1] + ". Перезапусти тикток.");
            showRegions();
        });
    }

    TextView sectionButton(String name, String sub, View.OnClickListener l) {
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(dp(16), dp(12), dp(16), dp(12));
        GradientDrawable bg = new GradientDrawable();
        bg.setColor(Color.parseColor("#1b1b1b"));
        bg.setCornerRadius(dp(14));
        box.setBackground(bg);

        TextView t1 = new TextView(this);
        t1.setText(name);
        t1.setTextColor(Color.WHITE);
        t1.setTextSize(17);
        t1.setTypeface(null, Typeface.BOLD);
        box.addView(t1);

        TextView t2 = new TextView(this);
        t2.setText(sub);
        t2.setTextColor(Color.parseColor("#888888"));
        t2.setTextSize(12);
        box.addView(t2);

        LinearLayout wrap = new LinearLayout(this);
        wrap.setOrientation(LinearLayout.VERTICAL);
        wrap.setPadding(0, dp(6), 0, 0);
        wrap.addView(box);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(8);
        wrap.setLayoutParams(lp);
        box.setOnClickListener(l);
        root.addView(wrap);
        return t1;
    }

    String currentRegionName() {
        String c = prefs.getString("region_code", "WW");
        for (String[] r : REGIONS) if (r[0].equals(c)) return r[1];
        return "Все страны";
    }

    void toast(String s) {
        Toast.makeText(this, s, Toast.LENGTH_SHORT).show();
    }

    int dp(int v) {
        return Math.round(v * getResources().getDisplayMetrics().density);
    }
}
