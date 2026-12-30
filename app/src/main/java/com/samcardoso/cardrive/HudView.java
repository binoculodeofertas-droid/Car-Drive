package com.samcardoso.cardrive;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.view.MotionEvent;
import android.view.View;

/** Painel, minimapa e botões de toque por cima do jogo. */
public class HudView extends View {
    private final Game game;
    private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);

    public HudView(Context context, Game game) {
        super(context);
        this.game = game;
    }

    // Botões: esquerda, direita, freio, acelerar
    private float[] button(int i) {
        float r = getHeight() * 0.11f;
        float y = getHeight() - r * 1.4f;
        float[] xs = {r * 1.5f, r * 4f, getWidth() - r * 4f, getWidth() - r * 1.5f};
        return new float[]{xs[i], y, r};
    }

    @Override
    public boolean onTouchEvent(MotionEvent e) {
        boolean[] pressed = new boolean[4];
        int action = e.getActionMasked();
        if (action != MotionEvent.ACTION_UP && action != MotionEvent.ACTION_CANCEL) {
            for (int p = 0; p < e.getPointerCount(); p++) {
                if (action == MotionEvent.ACTION_POINTER_UP && p == e.getActionIndex()) continue;
                for (int i = 0; i < 4; i++) {
                    float[] b = button(i);
                    if (Math.hypot(e.getX(p) - b[0], e.getY(p) - b[1]) < b[2] * 1.2f) pressed[i] = true;
                }
            }
        }
        game.left = pressed[0];
        game.right = pressed[1];
        game.brake = pressed[2];
        game.gas = pressed[3];
        return true;
    }

    @Override
    protected void onDraw(Canvas canvas) {
        float unit = getHeight() / 100f;
        synchronized (game) {
            paint.setTextAlign(Paint.Align.LEFT);
            paint.setTextSize(unit * 5.5f);
            paint.setShadowLayer(unit, 0, 0, Color.BLACK);
            paint.setColor(Color.WHITE);
            canvas.drawText("R$ " + game.money + "   Missões: " + game.completed, unit * 4, unit * 9, paint);
            canvas.drawText(game.missionText(), unit * 4, unit * 17, paint);
            String info = (int) Math.abs(game.speed * 3.6f) + " km/h   " + (int) game.distance(game.target) + " m";
            if (game.timeLeft > 0) info += "   " + (int) Math.ceil(game.timeLeft) + " s";
            canvas.drawText(info, unit * 4, unit * 25, paint);

            paint.setTextAlign(Paint.Align.CENTER);
            if (game.messageTime > 0) {
                paint.setColor(Color.YELLOW);
                paint.setTextSize(unit * 8);
                canvas.drawText(game.message, getWidth() / 2f, unit * 40, paint);
            }
            paint.clearShadowLayer();
            drawArrow(canvas, unit);
            drawMap(canvas, unit);
        }
        drawButtons(canvas, unit);
    }

    /** Seta que aponta o destino em relação à frente do carro. */
    private void drawArrow(Canvas canvas, float unit) {
        double angle = Math.atan2(game.target.x - game.x, game.target.z - game.z) - game.heading;
        canvas.save();
        canvas.translate(getWidth() / 2f, unit * 14);
        canvas.rotate((float) -Math.toDegrees(angle));
        android.graphics.Path path = new android.graphics.Path();
        path.moveTo(0, -unit * 7);
        path.lineTo(unit * 5, unit * 5);
        path.lineTo(0, unit * 2);
        path.lineTo(-unit * 5, unit * 5);
        path.close();
        paint.setColor(Color.rgb(34, 224, 107));
        canvas.drawPath(path, paint);
        canvas.restore();
    }

    private void drawMap(Canvas canvas, float unit) {
        float size = unit * 30;
        float left = getWidth() - size - unit * 3, top = unit * 3;
        float scale = size / Game.SIZE;
        paint.setColor(Color.argb(170, 20, 20, 20));
        canvas.drawRect(left, top, left + size, top + size, paint);
        // x é espelhado para o mapa bater com o que a câmera mostra
        paint.setColor(Color.argb(200, 110, 110, 110));
        for (Game.Building b : game.buildings) {
            float cx = left + size - b.x * scale, cz = top + size - b.z * scale;
            canvas.drawRect(cx - b.w * scale / 2, cz - b.d * scale / 2,
                    cx + b.w * scale / 2, cz + b.d * scale / 2, paint);
        }
        paint.setColor(Color.YELLOW);
        for (Game.Point p : game.coins) {
            canvas.drawCircle(left + size - p.x * scale, top + size - p.z * scale, unit, paint);
        }
        paint.setColor(Color.rgb(34, 224, 107));
        canvas.drawCircle(left + size - game.target.x * scale, top + size - game.target.z * scale, unit * 1.3f, paint);
        paint.setColor(Color.RED);
        canvas.drawCircle(left + size - game.x * scale, top + size - game.z * scale, unit * 1.3f, paint);
    }

    private void drawButtons(Canvas canvas, float unit) {
        String[] labels = {"◀", "▶", "FREIO", "ACEL"};
        boolean[] on = {game.left, game.right, game.brake, game.gas};
        paint.setTextAlign(Paint.Align.CENTER);
        paint.setTextSize(unit * 5);
        for (int i = 0; i < 4; i++) {
            float[] b = button(i);
            paint.setColor(Color.argb(on[i] ? 190 : 90, 0, 0, 0));
            canvas.drawCircle(b[0], b[1], b[2], paint);
            paint.setColor(Color.WHITE);
            canvas.drawText(labels[i], b[0], b[1] + unit * 1.8f, paint);
        }
    }
}
