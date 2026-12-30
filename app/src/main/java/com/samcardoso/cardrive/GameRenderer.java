package com.samcardoso.cardrive;

import android.opengl.GLES20;
import android.opengl.GLSurfaceView;
import android.opengl.Matrix;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.FloatBuffer;

import javax.microedition.khronos.egl.EGLConfig;
import javax.microedition.khronos.opengles.GL10;

/** Desenha tudo com cubos em OpenGL ES 2.0. */
public class GameRenderer implements GLSurfaceView.Renderer {
    private static final String VERTEX =
            "uniform mat4 uMvp; uniform mat4 uModel;"
            + "attribute vec3 aPos; attribute vec3 aNormal;"
            + "varying float vLight; varying float vDist;"
            + "void main(){"
            + "  vec3 n = normalize(mat3(uModel[0].xyz, uModel[1].xyz, uModel[2].xyz) * aNormal);"
            + "  vLight = 0.55 + 0.45 * max(dot(n, normalize(vec3(0.4, 0.8, 0.3))), 0.0);"
            + "  gl_Position = uMvp * vec4(aPos, 1.0);"
            + "  vDist = gl_Position.w;"
            + "}";
    private static final String FRAGMENT =
            "precision mediump float; uniform vec3 uColor;"
            + "varying float vLight; varying float vDist;"
            + "void main(){"
            + "  float fog = clamp((vDist - 90.0) / 160.0, 0.0, 1.0);"
            + "  gl_FragColor = vec4(mix(uColor * vLight, vec3(0.55, 0.75, 0.95), fog), 1.0);"
            + "}";

    private final Game game;
    private final Runnable onFrame;
    private final float[] view = new float[16], projection = new float[16], vp = new float[16];
    private final float[] model = new float[16], mvp = new float[16];
    private FloatBuffer cube;
    private int program, aPos, aNormal, uMvp, uModel, uColor;
    private long last;
    private float spin;

    public GameRenderer(Game game, Runnable onFrame) {
        this.game = game;
        this.onFrame = onFrame;
    }

    @Override
    public void onSurfaceCreated(GL10 gl, EGLConfig config) {
        program = GLES20.glCreateProgram();
        GLES20.glAttachShader(program, shader(GLES20.GL_VERTEX_SHADER, VERTEX));
        GLES20.glAttachShader(program, shader(GLES20.GL_FRAGMENT_SHADER, FRAGMENT));
        GLES20.glLinkProgram(program);
        aPos = GLES20.glGetAttribLocation(program, "aPos");
        aNormal = GLES20.glGetAttribLocation(program, "aNormal");
        uMvp = GLES20.glGetUniformLocation(program, "uMvp");
        uModel = GLES20.glGetUniformLocation(program, "uModel");
        uColor = GLES20.glGetUniformLocation(program, "uColor");
        cube = buildCube();
        GLES20.glEnable(GLES20.GL_DEPTH_TEST);
        GLES20.glClearColor(0.55f, 0.75f, 0.95f, 1f);
        last = 0;
    }

    private static int shader(int type, String source) {
        int id = GLES20.glCreateShader(type);
        GLES20.glShaderSource(id, source);
        GLES20.glCompileShader(id);
        int[] ok = new int[1];
        GLES20.glGetShaderiv(id, GLES20.GL_COMPILE_STATUS, ok, 0);
        if (ok[0] == 0) throw new RuntimeException(GLES20.glGetShaderInfoLog(id));
        return id;
    }

    private static FloatBuffer buildCube() {
        float[][] normals = {{1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}};
        float[] data = new float[6 * 6 * 6];
        int n = 0;
        int[][] corners = {{-1, -1}, {1, -1}, {1, 1}, {-1, -1}, {1, 1}, {-1, 1}};
        for (float[] normal : normals) {
            int axis = normal[0] != 0 ? 0 : normal[1] != 0 ? 1 : 2;
            for (int[] c : corners) {
                float[] p = new float[3];
                p[axis] = normal[axis] * 0.5f;
                p[(axis + 1) % 3] = c[0] * 0.5f;
                p[(axis + 2) % 3] = c[1] * 0.5f;
                for (float v : p) data[n++] = v;
                for (float v : normal) data[n++] = v;
            }
        }
        FloatBuffer buffer = ByteBuffer.allocateDirect(data.length * 4)
                .order(ByteOrder.nativeOrder()).asFloatBuffer();
        buffer.put(data).position(0);
        return buffer;
    }

    @Override
    public void onSurfaceChanged(GL10 gl, int width, int height) {
        GLES20.glViewport(0, 0, width, height);
        Matrix.perspectiveM(projection, 0, 60f, (float) width / height, 1f, 320f);
    }

    @Override
    public void onDrawFrame(GL10 gl) {
        long now = System.nanoTime();
        float dt = last == 0 ? 0 : Math.min(0.05f, (now - last) / 1e9f);
        last = now;
        spin += dt * 90;

        synchronized (game) {
            game.update(dt);

            GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT | GLES20.GL_DEPTH_BUFFER_BIT);
            float fx = (float) Math.sin(game.heading), fz = (float) Math.cos(game.heading);
            Matrix.setLookAtM(view, 0,
                    game.x - fx * 13, 7.5f, game.z - fz * 13,
                    game.x + fx * 6, 1f, game.z + fz * 6,
                    0, 1, 0);
            Matrix.multiplyMM(vp, 0, projection, 0, view, 0);

            GLES20.glUseProgram(program);
            cube.position(0);
            GLES20.glVertexAttribPointer(aPos, 3, GLES20.GL_FLOAT, false, 24, cube);
            cube.position(3);
            GLES20.glVertexAttribPointer(aNormal, 3, GLES20.GL_FLOAT, false, 24, cube);
            GLES20.glEnableVertexAttribArray(aPos);
            GLES20.glEnableVertexAttribArray(aNormal);

            drawCity();
            drawCar();
            drawMarkers();
        }
        onFrame.run();
    }

    private void drawCity() {
        float half = Game.SIZE / 2;
        box(half, -0.6f, half, Game.SIZE, 1f, Game.SIZE, 0, 0x3A3D42);   // asfalto
        for (int i = 0; i <= Game.BLOCKS; i++) {
            float c = Game.ROAD / 2 + i * Game.CELL;
            box(c, -0.08f, half, 0.3f, 0.1f, Game.SIZE, 0, 0xE8D35A);
            box(half, -0.09f, c, Game.SIZE, 0.1f, 0.3f, 0, 0xE8D35A);
        }
        for (Game.Building b : game.buildings) {
            box(b.x, 0.05f, b.z, Game.CELL - Game.ROAD, 0.1f, Game.CELL - Game.ROAD, 0, 0x9A9A9A);
            box(b.x, b.h / 2, b.z, b.w, b.h, b.d, 0, b.color);
        }
    }

    private void drawCar() {
        float a = (float) Math.toDegrees(game.heading);
        float fx = (float) Math.sin(game.heading), fz = (float) Math.cos(game.heading);
        float x = game.x, z = game.z;
        box(x, 0.9f, z, 2.2f, 0.8f, 4.2f, a, 0xE02828);
        box(x - fx * 0.3f, 1.65f, z - fz * 0.3f, 1.9f, 0.8f, 2f, a, 0x22303C);
        for (int side = -1; side <= 1; side += 2) {
            for (int end = -1; end <= 1; end += 2) {
                float wx = x + fx * end * 1.4f + fz * side * 1.15f;
                float wz = z + fz * end * 1.4f - fx * side * 1.15f;
                box(wx, 0.45f, wz, 0.45f, 0.9f, 0.9f, a, 0x111111);
            }
        }
    }

    private void drawMarkers() {
        if (game.missionType == Game.COLLECT) {
            for (Game.Point p : game.coins) box(p.x, 2f, p.z, 2f, 2f, 0.5f, spin, 0xFFD21E);
        } else {
            int color = game.missionType == Game.RACE ? 0xFF3BD0 : 0x22E06B;
            box(game.target.x, 9f, game.target.z, 1.2f, 18f, 1.2f, spin, color);
        }
    }

    private void box(float x, float y, float z, float w, float h, float d, float degrees, int color) {
        Matrix.setIdentityM(model, 0);
        Matrix.translateM(model, 0, x, y, z);
        Matrix.rotateM(model, 0, degrees, 0, 1, 0);
        Matrix.scaleM(model, 0, w, h, d);
        Matrix.multiplyMM(mvp, 0, vp, 0, model, 0);
        GLES20.glUniformMatrix4fv(uMvp, 1, false, mvp, 0);
        GLES20.glUniformMatrix4fv(uModel, 1, false, model, 0);
        GLES20.glUniform3f(uColor, ((color >> 16) & 255) / 255f, ((color >> 8) & 255) / 255f, (color & 255) / 255f);
        GLES20.glDrawArrays(GLES20.GL_TRIANGLES, 0, 36);
    }
}
