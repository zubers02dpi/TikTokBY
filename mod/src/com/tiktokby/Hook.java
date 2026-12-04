package com.tiktokby;

import android.content.Context;
import android.content.SharedPreferences;

public class Hook {
    private static volatile Context sCtx;

    public static void setContext(Context c) {
        sCtx = c.getApplicationContext();
    }

    public static String simCountryIso(String def) {
        return region(def);
    }

    public static String networkCountryIso(String def) {
        return region(def);
    }

    private static String region(String def) {
        try {
            Context c = sCtx;
            if (c == null) return def;
            SharedPreferences p = c.getSharedPreferences("tiktokby", 0);
            String code = p.getString("region_code", "WW");
            if (code == null || code.equals("WW") || code.length() != 2) return def;
            return code.toLowerCase();
        } catch (Throwable t) {
            return def;
        }
    }
}
