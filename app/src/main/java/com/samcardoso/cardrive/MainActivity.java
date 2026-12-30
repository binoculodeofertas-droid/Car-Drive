package com.samcardoso.cardrive;

import android.app.Activity;
import android.content.SharedPreferences;
import android.opengl.GLSurfaceView;
import android.os.Bundle;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;

public class MainActivity extends Activity {
    private Game game;
    private GLSurfaceView surface;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);

        SharedPreferences save = getSharedPreferences("save", MODE_PRIVATE);
        game = new Game(System.nanoTime(), save.getInt("money", 0), save.getInt("completed", 0));

        HudView hud = new HudView(this, game);
        surface = new GLSurfaceView(this);
        surface.setEGLContextClientVersion(2);
        surface.setRenderer(new GameRenderer(game, hud::postInvalidate));

        FrameLayout root = new FrameLayout(this);
        root.addView(surface);
        root.addView(hud);
        setContentView(root);
    }

    @Override
    public void onWindowFocusChanged(boolean focused) {
        super.onWindowFocusChanged(focused);
        if (focused) {
            getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                    | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                    | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        surface.onResume();
    }

    @Override
    protected void onPause() {
        synchronized (game) {
            getSharedPreferences("save", MODE_PRIVATE).edit()
                    .putInt("money", game.money)
                    .putInt("completed", game.completed)
                    .apply();
        }
        game.left = game.right = game.gas = game.brake = false;
        surface.onPause();
        super.onPause();
    }
}
