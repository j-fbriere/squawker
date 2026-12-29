package org.ca.squawker;

import android.app.Application;
import android.content.Context;
import androidx.multidex.MultiDex;

public class SquawkerApplication extends Application {
    @Override
    protected void attachBaseContext(Context base) {
        super.attachBaseContext(base);
        MultiDex.install(this);
    }

}
